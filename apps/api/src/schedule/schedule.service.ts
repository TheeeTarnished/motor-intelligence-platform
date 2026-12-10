import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import {
  CATEGORY_LABELS, TASK_LABELS, Task, compareSchedules, evaluateRecurring, itemTask, taskCovers,
  checkRequirements, FACT_LABELS,
} from './category-schedule';
import { resolveModelSpecs } from '../motorcycles/model-specs';
import { ridingWear, WEAR_REASON_LABELS, WearTrip } from './riding-wear';

export interface MotorcycleProfile {
  brand: string;
  model: string;
  productionYear: number;
  variant?: string | null;
}

export interface RuleProfile {
  brand?: string | null;
  model?: string | null;
  productionYearFrom?: number | null;
  productionYearTo?: number | null;
  variant?: string | null;
  sourceReference?: string | null;
  sourceVersion?: string | null;
  intervalKm?: number | null;
  intervalDays?: number | null;
  intervalMonths?: number | null;
  id?: string;
  componentId?: string | null;
  usageCondition?: string | null;
}

function normalized(value?: string | null): string | null {
  return value?.trim().toLocaleLowerCase() || null;
}

/** A rule must document exact make/model and an explicit model-year range. */
export function ruleMatchesMakeModelYear(rule: RuleProfile, motorcycle: MotorcycleProfile): boolean {
  if (!rule.sourceReference?.trim() || !rule.sourceVersion?.trim()) return false;
  if (!normalized(rule.brand) || !normalized(rule.model)) return false;
  if (normalized(rule.brand) !== normalized(motorcycle.brand)) return false;
  if (normalized(rule.model) !== normalized(motorcycle.model)) return false;
  if (rule.productionYearFrom == null || rule.productionYearTo == null) return false;
  return motorcycle.productionYear >= rule.productionYearFrom && motorcycle.productionYear <= rule.productionYearTo;
}

export function ruleMatchesProfile(rule: RuleProfile, motorcycle: MotorcycleProfile): boolean {
  if (!ruleMatchesMakeModelYear(rule, motorcycle)) return false;
  const ruleVariant = normalized(rule.variant);
  const motorcycleVariant = normalized(motorcycle.variant);
  // Known variant matches only the exact variant; unknown is distinct from a named variant.
  return ruleVariant === motorcycleVariant;
}

export function matchingSourcedProfileRules<T extends RuleProfile>(rules: T[], motorcycle: MotorcycleProfile): T[] {
  const makeModelYearMatches = rules.filter((rule) => ruleMatchesMakeModelYear(rule, motorcycle));
  // If the sourced profile identifies variants, a motorcycle without its variant is ambiguous;
  // do not fall back to an otherwise generic (null variant) rule.
  if (!normalized(motorcycle.variant) && makeModelYearMatches.some((rule) => normalized(rule.variant))) return [];
  return makeModelYearMatches.filter((rule) => ruleMatchesProfile(rule, motorcycle));
}

export interface ServiceBaseline {
  id: string;
  performedAt: Date;
  odometerValue?: number | null;
}

function addUtcMonths(date: Date, months: number): Date {
  const result = new Date(date);
  const day = result.getUTCDate();
  result.setUTCDate(1);
  result.setUTCMonth(result.getUTCMonth() + months);
  const lastDay = new Date(Date.UTC(result.getUTCFullYear(), result.getUTCMonth() + 1, 0)).getUTCDate();
  result.setUTCDate(Math.min(day, lastDay));
  return result;
}

/**
 * Next due point from the sourced rule interval and the last recorded service of that component.
 * Without a recorded service there is no baseline, so nothing is assumed (both values stay null).
 */
export function calculateDuePoint(rule: RuleProfile, lastService?: ServiceBaseline | null): { dueOdometer: number | null; dueDate: Date | null } {
  if (!lastService) return { dueOdometer: null, dueDate: null };
  const dueOdometer = rule.intervalKm && lastService.odometerValue != null
    ? lastService.odometerValue + rule.intervalKm
    : null;
  const dates: Date[] = [];
  if (rule.intervalDays) dates.push(new Date(lastService.performedAt.getTime() + rule.intervalDays * 24 * 60 * 60 * 1000));
  if (rule.intervalMonths) dates.push(addUtcMonths(lastService.performedAt, rule.intervalMonths));
  // Whichever interval is reached first applies.
  const dueDate = dates.length ? new Date(Math.min(...dates.map((date) => date.getTime()))) : null;
  return { dueOdometer, dueDate };
}

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * Per component: a non-normal usage profile uses the sourced severe-use rules for that exact condition
 * when they exist; otherwise the standard (usageCondition = null) rules. No multiplier is ever invented.
 */
export function selectRulesForUsageProfile<T extends RuleProfile>(rules: T[], usageProfile?: string | null): { rules: T[]; usageProfileAppliedComponentIds: Set<string> } {
  const profile = normalized(usageProfile) || 'normal';
  const standard = rules.filter((rule) => !normalized(rule.usageCondition));
  if (profile === 'normal') return { rules: standard, usageProfileAppliedComponentIds: new Set() };
  const severe = rules.filter((rule) => normalized(rule.usageCondition) === profile);
  const severeComponentIds = new Set(severe.map((rule) => rule.componentId).filter((id): id is string => !!id));
  return {
    rules: [...severe, ...standard.filter((rule) => !rule.componentId || !severeComponentIds.has(rule.componentId))],
    usageProfileAppliedComponentIds: severeComponentIds,
  };
}

/**
 * Remaining life of the interval: 100 - max(km used / interval km, days used / interval days) * 100, clamped 0..100.
 * Null when there is no service baseline. No colour bands or thresholds are applied here.
 */
export function calculateCondition(
  rule: RuleProfile,
  lastService: ServiceBaseline | null | undefined,
  currentOdometer: number,
  dueDate: Date | null,
  now = new Date(),
): { conditionPercent: number | null; remainingKm: number | null; remainingDays: number | null } {
  if (!lastService) return { conditionPercent: null, remainingKm: null, remainingDays: null };
  const ratios: number[] = [];
  let remainingKm: number | null = null;
  let remainingDays: number | null = null;
  if (rule.intervalKm && lastService.odometerValue != null) {
    const used = Math.max(0, currentOdometer - lastService.odometerValue);
    ratios.push(used / rule.intervalKm);
    remainingKm = lastService.odometerValue + rule.intervalKm - currentOdometer;
  }
  if (dueDate) {
    const intervalDays = (dueDate.getTime() - lastService.performedAt.getTime()) / DAY_MS;
    const usedDays = Math.max(0, (now.getTime() - lastService.performedAt.getTime()) / DAY_MS);
    if (intervalDays > 0) ratios.push(usedDays / intervalDays);
    remainingDays = Math.ceil((dueDate.getTime() - now.getTime()) / DAY_MS);
  }
  if (!ratios.length) return { conditionPercent: null, remainingKm, remainingDays };
  const conditionPercent = Math.round(Math.min(100, Math.max(0, 100 - Math.max(...ratios) * 100)));
  return { conditionPercent, remainingKm, remainingDays };
}

export const NO_SOURCED_DATA_MESSAGE = 'Belum ada data bersumber untuk motor ini. Jadwal tidak dihitung dan tidak ada interval yang diasumsikan.';

@Injectable()
export class ScheduleService {
  constructor(private readonly prisma: PrismaService) {}

  async listForMotorcycle(ownerId: string, motorcycleId: string) {
    const motorcycle = await this.prisma.db.motorcycle.findFirst({ where: { id: motorcycleId, ownerId } });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
    // Category-scoped data (e.g. the matic source) takes precedence; per-model legacy rules keep working otherwise.
    const categoryResult = await this.categorySchedules(ownerId, motorcycle);
    if (categoryResult) return categoryResult;
    const rules = await this.prisma.db.maintenanceRule.findMany({
      where: { isActive: true, vehicleCategory: null, sourceReference: { not: null }, sourceVersion: { not: null } },
      include: { component: true },
    });
    const applicable = matchingSourcedProfileRules(rules, motorcycle)
      .filter((rule) => (rule.intervalKm ?? 0) > 0 || (rule.intervalDays ?? 0) > 0 || (rule.intervalMonths ?? 0) > 0);
    if (applicable.length === 0) return this.unreliable(motorcycle.usageProfile);

    const componentIds = new Set(applicable.map((rule) => rule.componentId).filter(Boolean));
    const compatibleComponents = await this.prisma.db.component.findMany({
      where: { id: { in: [...componentIds] }, isActive: true },
    });
    const profile = {
      driveType: motorcycle.driveType,
      coolingType: motorcycle.coolingType,
      frontBrakeType: motorcycle.frontBrakeType,
      rearBrakeType: motorcycle.rearBrakeType,
    };
    const compatibleComponentIds = new Set(
      compatibleComponents
        .filter((component) => this.componentMatchesProfile(component, profile))
        .map((component) => component.id),
    );
    // A rule without a component cannot be tied to service history, so it cannot produce a due point.
    const compatibleRules = applicable.filter((rule) => rule.componentId && compatibleComponentIds.has(rule.componentId));
    const { rules: usableRules, usageProfileAppliedComponentIds } = selectRulesForUsageProfile(compatibleRules, motorcycle.usageProfile);
    if (usableRules.length === 0) return this.unreliable(motorcycle.usageProfile);

    const now = new Date();
    const currentOdometer = motorcycle.currentOdometer ?? 0;
    const serviceRecords = await this.prisma.db.maintenanceRecord.findMany({
      where: { motorcycleId, items: { some: { componentId: { in: usableRules.map((rule) => rule.componentId as string) } } } },
      select: { id: true, performedAt: true, odometerValue: true, createdAt: true, items: { select: { componentId: true } } },
      orderBy: [{ performedAt: 'desc' }, { createdAt: 'desc' }],
    });
    for (const rule of usableRules) {
      const lastService = serviceRecords.find((record) => record.items.some((item) => item.componentId === rule.componentId)) ?? null;
      const { dueOdometer, dueDate } = calculateDuePoint(rule, lastService);
      const data = {
        lastRecordId: lastService?.id ?? null,
        dueOdometer,
        dueDate,
        status: this.calculateDueStatus(currentOdometer, dueOdometer, dueDate, now),
        calculatedAt: now,
      };
      await this.prisma.db.maintenanceSchedule.upsert({
        where: { motorcycleId_ruleId: { motorcycleId, ruleId: rule.id } },
        create: { motorcycleId, ruleId: rule.id, ...data },
        update: data,
      });
    }

    const schedules = await this.prisma.db.maintenanceSchedule.findMany({
      where: { motorcycleId, ruleId: { in: usableRules.map((rule) => rule.id) } },
      include: { rule: { include: { component: true } }, lastRecord: true },
    });
    const result = schedules.map((schedule) => ({
      ...schedule,
      dueStatus: this.calculateDueStatus(currentOdometer, schedule.dueOdometer, schedule.dueDate, now),
      ...calculateCondition(schedule.rule, schedule.lastRecord, currentOdometer, schedule.dueDate, now),
      source: { reference: schedule.rule.sourceReference, version: schedule.rule.sourceVersion, note: schedule.rule.sourceNote },
      usageCondition: schedule.rule.usageCondition ?? null,
      usageProfileApplied: !!schedule.rule.componentId && usageProfileAppliedComponentIds.has(schedule.rule.componentId),
    }));

    for (const schedule of result) {
      await this.notify(ownerId, motorcycle, {
        ruleId: schedule.ruleId,
        status: schedule.dueStatus,
        label: schedule.rule.component?.name || 'Perawatan',
        cycleStart: schedule.lastRecord?.createdAt ?? null,
      });
    }

    return { reliable: true, usageProfile: motorcycle.usageProfile, message: null, schedules: result };
  }

  /** In-app reminder for due/overdue items; one per status per service cycle (a new service record starts a new cycle). */
  private async notify(ownerId: string, motorcycle: any, item: { ruleId: string; status: string; label: string; cycleStart: Date | null }) {
    if (item.status !== 'due' && item.status !== 'overdue') return;
    const overdue = item.status === 'overdue';
    const title = overdue ? 'Perawatan motor telah melewati jadwal' : 'Perawatan motor jatuh tempo';
    const body = `${item.label} ${overdue ? 'telah melewati jadwal' : 'sudah jatuh tempo'} untuk ${motorcycle.brand} ${motorcycle.model}.`;
    await this.prisma.db.$transaction(async (tx: any) => {
      const existing = await tx.notification.findFirst({
        where: { userId: ownerId, motorcycleId: motorcycle.id, scheduleRuleId: item.ruleId },
        orderBy: { createdAt: 'desc' },
      });
      if (existing?.title === title && existing.createdAt >= (item.cycleStart ?? new Date(0))) return;
      await tx.notification.create({ data: {
        userId: ownerId, motorcycleId: motorcycle.id, scheduleRuleId: item.ruleId, title, body, status: 'unread',
      } });
    });
  }

  /**
   * Category-scoped schedule. Returns null only when no category data exists at all and no legacy rule
   * could apply either way; otherwise it answers for the motorcycle's category, never mixing categories.
   */
  private async categorySchedules(ownerId: string, motorcycle: any) {
    const db = this.prisma.db;
    const category: string | null = motorcycle.category ?? null;
    const base = { category, usageProfile: motorcycle.usageProfile ?? 'normal', schedules: [], symptomChecks: [], notes: [] };
    const anyCategoryData = await db.maintenanceRule.count({ where: { isActive: true, vehicleCategory: { not: null } } });
    if (!anyCategoryData) return null;
    if (!category) {
      return { ...base, reliable: false, coverage: 'category_unknown', message: 'Kategori motor belum diisi. Ubah data motor dan pilih kategorinya agar jadwal servis dapat dihitung.' };
    }
    const categoryRules = await db.maintenanceRule.count({ where: { isActive: true, vehicleCategory: category } });
    if (!categoryRules) {
      const legacy = await db.maintenanceRule.count({ where: { isActive: true, vehicleCategory: null } });
      if (legacy) return null;
      return { ...base, reliable: false, coverage: 'category_without_data', message: `Data perawatan untuk ${CATEGORY_LABELS[category] ?? category} belum tersedia, jadi jadwal servis belum dapat dihitung.` };
    }

    const sourceModels = await db.maintenanceSourceModel.findMany({ where: { isActive: true, vehicleCategory: category } });
    const sourceModel = sourceModels.find((m: any) => normalized(m.brand) === normalized(motorcycle.brand) && normalized(m.model) === normalized(motorcycle.model));
    if (!sourceModel) {
      return { ...base, reliable: false, coverage: 'model_not_covered', message: `${motorcycle.brand} ${motorcycle.model} belum tercakup data perawatan ${CATEGORY_LABELS[category] ?? category}, jadi jadwal servis belum dapat dihitung.` };
    }

    const coolingType: string | null = sourceModel.coolingType ?? motorcycle.coolingType ?? null;
    const profile = normalized(motorcycle.usageProfile) || 'normal';
    const heavyUse = profile !== 'normal';
    const allRules = await db.maintenanceRule.findMany({
      where: { isActive: true, vehicleCategory: category, sourceReference: sourceModel.sourceReference, sourceVersion: sourceModel.sourceVersion },
      include: { component: true },
    });
    const matchesMotor = (rule: any) =>
      (!rule.brand || normalized(rule.brand) === normalized(motorcycle.brand))
      && (!rule.model || normalized(rule.model) === normalized(motorcycle.model))
      && (!rule.coolingType || rule.coolingType === coolingType)
      && (!rule.usageCondition || normalized(rule.usageCondition) === profile);
    // Facts fixed for this model and year come first. For a model in the spec table a blank fact is the
    // user's choice (variant or change-over year), so the source's fuel system is not used there.
    const specs = resolveModelSpecs(motorcycle.brand, motorcycle.model, motorcycle.productionYear);
    const facts = {
      fuelSystem: specs.fuelSystem ?? motorcycle.fuelSystem ?? (specs.covered ? null : sourceModel.fuelSystem) ?? null,
      frontBrakeType: specs.frontBrakeType ?? motorcycle.frontBrakeType ?? null,
      rearBrakeType: specs.rearBrakeType ?? motorcycle.rearBrakeType ?? null,
      clutchType: specs.clutchType,
    };
    // Rules whose motor facts are unknown become notes ("isi jenis rem ..."), never a guessed schedule.
    const missingFacts = new Map<string, string[]>();
    const candidates = allRules.filter(matchesMotor).filter((rule: any) => {
      const check = checkRequirements(rule.requires, facts);
      if (check.status === 'unmet') return false;
      if (check.status === 'unknown') missingFacts.set(rule.id, check.missing);
      return true;
    });
    // Most specific wins per component+task: model-specific over category-wide, sourced severe-use over standard.
    const specificity = (rule: any) => (rule.model ? 4 : 0) + (rule.brand ? 2 : 0) + (rule.usageCondition ? 1 : 0);
    const best = new Map<string, any>();
    for (const rule of candidates) {
      const key = `${rule.componentId}|${rule.task}|${rule.scheduleKind}`;
      const current = best.get(key);
      if (!current || specificity(rule) > specificity(current)) best.set(key, rule);
    }
    const rules = [...best.values()];

    const now = new Date();
    const currentOdometer = motorcycle.currentOdometer ?? 0;
    const records = await db.maintenanceRecord.findMany({
      where: { motorcycleId: motorcycle.id },
      select: { id: true, type: true, performedAt: true, odometerValue: true, createdAt: true, items: { select: { componentId: true, task: true } } },
      orderBy: [{ performedAt: 'desc' }, { createdAt: 'desc' }],
    });
    // GPS trips counted on this motorcycle, for wear from traffic and slopes (riding-wear.ts).
    const trips: WearTrip[] = await db.trip.findMany({
      where: { motorcycleId: motorcycle.id, status: 'assigned' },
      select: {
        startedAt: true, distanceMeters: true, durationSeconds: true, restSeconds: true,
        slowSeconds: true, stopoverSeconds: true, uphillMeters: true, downhillMeters: true,
      },
    });
    const lastFor = (componentId: string, task: Task) => records.find((record: any) =>
      record.items.some((item: any) => item.componentId === componentId && taskCovers(itemTask(item, record.type), task))) ?? null;

    const view = (rule: any) => ({
      ruleId: rule.id,
      componentId: rule.componentId,
      component: rule.component ? { id: rule.component.id, code: rule.component.code, name: rule.component.name, group: rule.component.groupName, description: rule.component.description } : null,
      task: rule.task,
      taskLabel: TASK_LABELS[rule.task as Task] ?? rule.task,
      interval: { kmMin: rule.intervalKm, kmMax: rule.intervalKmMax, monthsMin: rule.intervalMonths, monthsMax: rule.intervalMonthsMax, atKm: rule.atKm },
      signs: rule.signsText ?? null,
      source: { reference: rule.sourceReference, version: rule.sourceVersion, note: rule.sourceNote },
      missingFacts: (missingFacts.get(rule.id) ?? []).map((key) => FACT_LABELS[key] ?? key),
    });
    const known = (rule: any) => !missingFacts.has(rule.id);

    const schedules: any[] = [];
    for (const rule of rules.filter((r: any) => r.scheduleKind === 'recurring' && known(r))) {
      const last = lastFor(rule.componentId, rule.task as Task);
      const wear = ridingWear(rule.component?.code, rule, trips, last?.performedAt ?? null, heavyUse);
      const evaluation = evaluateRecurring(rule, last, currentOdometer, heavyUse, now, wear.extraKm);
      const data = {
        lastRecordId: last?.id ?? null,
        dueOdometer: evaluation.dueOdometer,
        dueDate: evaluation.dueDate,
        overdueOdometer: evaluation.overdueOdometer,
        overdueDate: evaluation.overdueDate,
        status: evaluation.status,
        calculatedAt: now,
      };
      await db.maintenanceSchedule.upsert({
        where: { motorcycleId_ruleId: { motorcycleId: motorcycle.id, ruleId: rule.id } },
        create: { motorcycleId: motorcycle.id, ruleId: rule.id, ...data },
        update: data,
      });
      schedules.push({
        ...view(rule),
        ...evaluation,
        dueStatus: evaluation.status,
        heavyUseApplied: heavyUse,
        ridingWear: { extraKm: wear.extraKm, maxFactor: wear.maxFactor, reasons: wear.reasons.map((r) => WEAR_REASON_LABELS[r]) },
        lastService: last ? { recordId: last.id, performedAt: last.performedAt, odometerValue: last.odometerValue } : null,
      });
      await this.notify(ownerId, motorcycle, {
        ruleId: rule.id, status: evaluation.status, label: `${TASK_LABELS[rule.task as Task] ?? ''} ${rule.component?.name?.toLowerCase() ?? 'perawatan'}`.trim(), cycleStart: last?.createdAt ?? null,
      });
    }
    // One-time items (e.g. KPB 1) are shown only before their km point while not yet recorded.
    for (const rule of rules.filter((r: any) => r.scheduleKind === 'once' && known(r))) {
      if (lastFor(rule.componentId, rule.task as Task) || !rule.atKm || currentOdometer >= rule.atKm) continue;
      schedules.push({
        ...view(rule), status: 'upcoming', dueStatus: 'upcoming', dueOdometer: rule.atKm, dueDate: null,
        overdueOdometer: null, overdueDate: null, remainingKm: rule.atKm - currentOdometer, remainingDays: null,
        conditionPercent: null, heavyUseApplied: false, lastService: null,
      });
    }
    schedules.sort(compareSchedules);

    return {
      ...base,
      reliable: true,
      coverage: 'covered',
      message: null,
      coolingType,
      source: { reference: sourceModel.sourceReference, version: sourceModel.sourceVersion },
      heavyUseApplied: heavyUse,
      schedules,
      symptomChecks: rules.filter((r: any) => r.scheduleKind === 'symptom').map(view),
      notes: rules.filter((r: any) => r.scheduleKind === 'conditional' || (r.scheduleKind !== 'symptom' && !known(r))).map(view),
      fuelSystem: facts.fuelSystem,
    };
  }

  private unreliable(usageProfile?: string | null) {
    return { reliable: false, usageProfile: usageProfile ?? 'normal', message: NO_SOURCED_DATA_MESSAGE, schedules: [] };
  }

  private componentMatchesProfile(component: any, motorcycle: { driveType?: string | null; coolingType?: string | null; frontBrakeType?: string | null; rearBrakeType?: string | null }): boolean {
    const applicability = component.applicability;
    if (!applicability || typeof applicability !== 'object') return true;
    const supports = (profileValue: string | null | undefined, allowed: unknown): boolean => {
      if (!Array.isArray(allowed) || allowed.length === 0) return true;
      return !!profileValue && allowed.some((value) => typeof value === 'string' && normalized(value) === normalized(profileValue));
    };
    return supports(motorcycle.driveType, applicability.driveTypes)
      && supports(motorcycle.coolingType, applicability.coolingTypes)
      && supports(motorcycle.frontBrakeType, applicability.frontBrakeTypes)
      && supports(motorcycle.rearBrakeType, applicability.rearBrakeTypes);
  }

  calculateDueStatus(currentOdometer: number, dueOdometer?: number | null, dueDate?: Date | null, now = new Date()): 'overdue' | 'due' | 'upcoming' | 'unknown' {
    if (dueOdometer == null && dueDate == null) return 'unknown';
    if ((dueOdometer != null && currentOdometer >= dueOdometer) || (dueDate != null && dueDate <= now)) return 'overdue';
    return 'upcoming';
  }
}
