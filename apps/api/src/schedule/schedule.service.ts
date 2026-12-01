import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';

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
    const rules = await this.prisma.db.maintenanceRule.findMany({
      where: { isActive: true, sourceReference: { not: null }, sourceVersion: { not: null } },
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

    const notifySchedules = result.filter((schedule) => schedule.dueStatus === 'due' || schedule.dueStatus === 'overdue');
    for (const schedule of notifySchedules) {
      const status = schedule.dueStatus;
      const title = status === 'overdue' ? 'Perawatan motor telah melewati jadwal' : 'Perawatan motor jatuh tempo';
      const body = `${schedule.rule.component?.name || 'Perawatan'} ${status === 'overdue' ? 'telah melewati jadwal' : 'sudah jatuh tempo'} untuk ${motorcycle.brand} ${motorcycle.model}.`;

      await this.prisma.db.$transaction(async (tx: any) => {
        const existing = await tx.notification.findFirst({
          where: { userId: ownerId, motorcycleId, scheduleRuleId: schedule.ruleId },
          orderBy: { createdAt: 'desc' },
        });
        // Same alert already sent for this service cycle; a new service record starts a new cycle.
        const cycleStart = schedule.lastRecord?.createdAt ?? new Date(0);
        if (existing?.title === title && existing.createdAt >= cycleStart) return;
        await tx.notification.create({ data: {
          userId: ownerId,
          motorcycleId,
          scheduleRuleId: schedule.ruleId,
          title,
          body,
          status: 'unread',
        } });
      });
    }

    return { reliable: true, usageProfile: motorcycle.usageProfile, message: null, schedules: result };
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
