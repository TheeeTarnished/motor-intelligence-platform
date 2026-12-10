import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { ScheduleService } from '../schedule/schedule.service';
import { identifyDiagnosticComponent, isComponentCompatible } from './basic-questions';
import {
  ScheduleItem, SavedInspection, averageKmPerDay, compareByPriority, evaluateComponent,
} from './component-status';
import { VERDICT_LABELS, Verdict } from './scoring';

/** Only results the user saved (N8) count for the component condition. */
export const SAVED_STATUS = 'saved';

interface OverviewComponent {
  id: string;
  code: string;
  name: string;
  group: string | null;
  description: string | null;
  schedules: any[];
  notes: any[];
  symptomChecks: any[];
}

/** Components listed by the motorcycle's schedule overview, so category, cooling, brakes and fuel filters stay in one place. */
export function componentsFromOverview(overview: any): OverviewComponent[] {
  const byId = new Map<string, OverviewComponent>();
  const add = (item: any, kind: 'schedules' | 'notes' | 'symptomChecks') => {
    const component = item.component ?? item.rule?.component;
    if (!component?.id) return;
    let entry = byId.get(component.id);
    if (!entry) {
      entry = {
        id: component.id, code: component.code, name: component.name,
        group: component.group ?? component.groupName ?? null, description: component.description ?? null,
        schedules: [], notes: [], symptomChecks: [],
      };
      byId.set(component.id, entry);
    }
    entry[kind].push(item);
  };
  for (const item of overview?.schedules ?? []) add(item, 'schedules');
  for (const item of overview?.notes ?? []) add(item, 'notes');
  for (const item of overview?.symptomChecks ?? []) add(item, 'symptomChecks');
  return [...byId.values()];
}

function scheduleItem(schedule: any): ScheduleItem {
  return {
    task: schedule.task ?? 'service',
    taskLabel: schedule.taskLabel ?? 'Servis',
    status: schedule.dueStatus ?? schedule.status ?? 'unknown',
    remainingKm: schedule.remainingKm ?? null,
    remainingDays: schedule.remainingDays ?? null,
    conditionPercent: schedule.conditionPercent ?? null,
    interval: schedule.interval ?? (schedule.rule ? { kmMin: schedule.rule.intervalKm, monthsMin: schedule.rule.intervalMonths } : null),
  };
}

@Injectable()
export class ComponentStatusService {
  constructor(private readonly prisma: PrismaService, private readonly schedules: ScheduleService) {}

  async list(ownerId: string, motorcycleId: string) {
    const db = this.prisma.db;
    const overview: any = await this.schedules.listForMotorcycle(ownerId, motorcycleId);
    const motorcycle = await db.motorcycle.findFirst({ where: { id: motorcycleId, ownerId } });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
    const components = componentsFromOverview(overview);
    const ids = components.map((c) => c.id);
    const [sessions, items, logs] = await Promise.all([
      db.diagnosticSession.findMany({
        where: { motorcycleId, userId: ownerId, status: SAVED_STATUS, componentId: { in: ids } },
        include: { result: true }, orderBy: { completedAt: 'desc' },
      }),
      db.maintenanceItem.findMany({
        where: { componentId: { in: ids }, maintenanceRecord: { motorcycleId } },
        select: { componentId: true, maintenanceRecord: { select: { performedAt: true, createdAt: true } } },
      }),
      db.odometerLog.findMany({ where: { motorcycleId }, select: { odometerValue: true, recordedAt: true } }),
    ]);
    const kmPerDay = averageKmPerDay(logs);
    const now = new Date();
    const currentOdometer = motorcycle.currentOdometer ?? 0;

    const result = components.map((component) => {
      const session = sessions.find((s: any) => s.componentId === component.id && s.result);
      const inspection: SavedInspection | null = session ? {
        sessionId: session.id,
        completedAt: session.completedAt ?? session.startedAt,
        odometerValue: session.odometerValue ?? null,
        symptomPercent: session.result.symptomPercent ?? null,
        safetyWarning: !!session.result.safetyWarning,
        recommendation: session.result.recommendation ?? null,
      } : null;
      const missingFacts = [...new Set(component.notes.flatMap((note: any) => note.missingFacts ?? []))] as string[];
      const evaluation = evaluateComponent({
        name: component.name,
        schedules: component.schedules.map(scheduleItem),
        missingFacts,
        asNeeded: component.symptomChecks.length > 0 || component.notes.some((note: any) => !(note.missingFacts ?? []).length),
        inspection,
        services: items.filter((item: any) => item.componentId === component.id).map((item: any) => item.maintenanceRecord),
        currentOdometer,
        kmPerDay,
        now,
      });
      const key = identifyDiagnosticComponent(component);
      return {
        componentId: component.id,
        code: component.code,
        name: component.name,
        group: component.group,
        description: component.description,
        ...evaluation,
        inspection: evaluation.inspection && session ? {
          ...evaluation.inspection,
          verdict: session.result.verdict,
          verdictLabel: session.result.verdict ? VERDICT_LABELS[session.result.verdict as Verdict] ?? null : null,
          summary: session.result.summary,
          possibleSymptoms: session.result.possibleSymptomsJson ?? [],
        } : null,
        diagnosable: !!key && isComponentCompatible(key, { ...motorcycle, coolingType: overview.coolingType ?? motorcycle.coolingType }),
        signs: [...component.schedules, ...component.symptomChecks, ...component.notes].map((s: any) => s.signs).filter(Boolean)[0] ?? null,
        schedules: component.schedules.map((s: any) => ({
          ruleId: s.ruleId, task: s.task, taskLabel: s.taskLabel, status: s.dueStatus ?? s.status,
          remainingKm: s.remainingKm, remainingDays: s.remainingDays, intervalPercent: s.conditionPercent,
          interval: s.interval, dueOdometer: s.dueOdometer, dueDate: s.dueDate, lastService: s.lastService ?? null,
          source: s.source ?? null,
          ridingWear: s.ridingWear ?? null,
        })),
        notes: [...component.symptomChecks, ...component.notes].map((n: any) => ({
          taskLabel: n.taskLabel, signs: n.signs, note: n.source?.note ?? null, missingFacts: n.missingFacts ?? [],
        })),
      };
    }).sort(compareByPriority);

    return {
      reliable: overview.reliable !== false,
      message: overview.message ?? null,
      currentOdometer,
      kmPerDay,
      components: result,
    };
  }

  /** Services and saved AI inspections of one component, newest first. Nothing is filtered out or deleted. */
  async history(ownerId: string, motorcycleId: string, componentId: string) {
    const db = this.prisma.db;
    const motorcycle = await db.motorcycle.findFirst({ where: { id: motorcycleId, ownerId }, select: { id: true } });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
    const component = await db.component.findUnique({ where: { id: componentId } });
    if (!component) throw new NotFoundException({ code: 'COMPONENT_NOT_FOUND', message: 'Component not found' });
    const [records, sessions] = await Promise.all([
      db.maintenanceRecord.findMany({
        where: { motorcycleId, items: { some: { componentId } } },
        include: { items: { where: { componentId } } },
        orderBy: [{ performedAt: 'desc' }, { createdAt: 'desc' }],
      }),
      db.diagnosticSession.findMany({
        where: { motorcycleId, userId: ownerId, componentId, status: SAVED_STATUS },
        include: { result: true }, orderBy: { completedAt: 'desc' },
      }),
    ]);
    const entries = [
      ...records.map((record: any) => ({
        kind: 'service' as const,
        id: record.id,
        date: record.performedAt,
        odometerValue: record.odometerValue,
        type: record.type,
        title: record.items.map((item: any) => item.itemName || item.action).join(', '),
        tasks: record.items.map((item: any) => item.task).filter(Boolean),
        workshopName: record.workshopName,
        cost: record.cost,
        notes: record.notes,
      })),
      ...sessions.filter((session: any) => session.result).map((session: any) => ({
        kind: 'inspection' as const,
        id: session.id,
        date: session.completedAt ?? session.startedAt,
        odometerValue: session.odometerValue,
        symptomPercent: session.result.symptomPercent,
        conditionPercent: session.result.conditionPercent,
        verdictLabel: session.result.verdict ? VERDICT_LABELS[session.result.verdict as Verdict] ?? null : null,
        safetyWarning: session.result.safetyWarning,
        summary: session.result.summary,
      })),
    ].sort((a, b) => new Date(b.date).getTime() - new Date(a.date).getTime());
    return { component: { id: component.id, code: component.code, name: component.name }, entries };
  }
}
