import { readFileSync } from 'fs';
import { join } from 'path';
import { categoryRuleFileSchema } from '../importer/category-rules';
import { compareSchedules, evaluateRecurring, itemTask, taskCovers } from './category-schedule';
import { ScheduleService } from './schedule.service';

const oil = { intervalKm: 2000, intervalKmMax: 4000, intervalMonths: 2, intervalMonthsMax: 3 };
const base = { performedAt: new Date('2026-01-01T00:00:00Z'), odometerValue: 10000 };
const jan10 = new Date('2026-01-10T00:00:00Z');

describe('sourced range evaluation (decision B)', () => {
  it('is upcoming before the lower bound, due between bounds, overdue past the upper bound', () => {
    expect(evaluateRecurring(oil, base, 11000, false, jan10).status).toBe('upcoming');
    expect(evaluateRecurring(oil, base, 12500, false, jan10).status).toBe('due');
    expect(evaluateRecurring(oil, base, 14000, false, jan10).status).toBe('overdue');
  });

  it('uses whichever of km or months is reached first', () => {
    expect(evaluateRecurring(oil, base, 10100, false, new Date('2026-03-05T00:00:00Z')).status).toBe('due');
    expect(evaluateRecurring(oil, base, 10100, false, new Date('2026-04-02T00:00:00Z')).status).toBe('overdue');
  });

  it('heavy use makes the lower bound the overdue point', () => {
    expect(evaluateRecurring(oil, base, 12500, true, jan10).status).toBe('overdue');
  });

  it('reports due/overdue points and km left to the next threshold', () => {
    const e = evaluateRecurring(oil, base, 11000, false, jan10);
    expect(e).toMatchObject({ dueOdometer: 12000, overdueOdometer: 14000, remainingKm: 1000 });
    expect(evaluateRecurring(oil, base, 12500, false, jan10).remainingKm).toBe(1500);
  });

  it('never guesses without a recorded service', () => {
    expect(evaluateRecurring(oil, null, 50000, false, jan10)).toMatchObject({ status: 'unknown', dueOdometer: null, overdueOdometer: null });
  });

  it('single-value intervals go straight to overdue at that point', () => {
    const plug = { intervalKm: 4000, intervalKmMax: 4000 };
    expect(evaluateRecurring(plug, base, 13999, false, jan10).status).toBe('upcoming');
    expect(evaluateRecurring(plug, base, 14000, false, jan10).status).toBe('overdue');
  });
});

describe('tasks', () => {
  it('a replacement renews lighter tasks; an inspection does not renew a replacement', () => {
    expect(taskCovers('replace', 'inspect')).toBe(true);
    expect(taskCovers('inspect', 'replace')).toBe(false);
    expect(taskCovers('service', 'adjust')).toBe(true);
    expect(taskCovers('service', 'replace')).toBe(false);
  });

  it('maps records saved before tasks existed', () => {
    expect(itemTask({ task: null }, 'replacement')).toBe('replace');
    expect(itemTask({ task: null }, 'maintenance')).toBe('service');
    expect(itemTask({ task: 'clean' }, 'maintenance')).toBe('clean');
  });

  it('orders overdue, due, upcoming (closest first), unknown', () => {
    const rows = [
      { id: 'u', status: 'unknown' as const, remainingKm: null, remainingDays: null },
      { id: 'far', status: 'upcoming' as const, remainingKm: 5000, remainingDays: null },
      { id: 'o', status: 'overdue' as const, remainingKm: -100, remainingDays: null },
      { id: 'near', status: 'upcoming' as const, remainingKm: 200, remainingDays: null },
      { id: 'd', status: 'due' as const, remainingKm: 900, remainingDays: null },
    ];
    expect(rows.sort(compareSchedules).map((r) => r.id)).toEqual(['o', 'd', 'near', 'far', 'u']);
  });
});

describe('matic data file', () => {
  const file = categoryRuleFileSchema.parse(JSON.parse(readFileSync(join(__dirname, '../../../../docs/data/matic-maintenance-v1.json'), 'utf8')));

  it('is valid, matic-only, and keeps the source values', () => {
    expect(file.vehicleCategory).toBe('matic');
    const engineOil = file.rules.find((r) => r.componentCode === 'engine-oil' && r.task === 'replace')!;
    expect(engineOil).toMatchObject({ intervalKmMin: 2000, intervalKmMax: 4000, intervalMonthsMin: 2, intervalMonthsMax: 3 });
    expect(file.rules.find((r) => r.componentCode === 'cooling-system')!.coolingType).toBe('liquid');
    expect(file.rules.some((r) => r.componentCode === 'chain-gears')).toBe(false);
    expect(file.models.some((m) => m.model === 'Xmax Connected')).toBe(false);
  });
});

describe('category schedules never mix categories', () => {
  const motor = (over: Record<string, unknown>) => ({
    id: 'm1', brand: 'Honda', model: 'Vario 125', category: 'matic', currentOdometer: 12500, usageProfile: 'normal', coolingType: null, ...over,
  });
  const prisma = (motorcycle: any, ruleCounts: Record<string, number>, sourceModels: any[], rules: any[], records: any[] = []) => ({
    db: {
      motorcycle: { findFirst: jest.fn().mockResolvedValue(motorcycle) },
      maintenanceRule: {
        count: jest.fn(async ({ where }: any) => {
          if (where.vehicleCategory === null) return ruleCounts.legacy ?? 0;
          if (where.vehicleCategory?.not === null) return ruleCounts.any ?? 0;
          return ruleCounts[where.vehicleCategory] ?? 0;
        }),
        findMany: jest.fn().mockResolvedValue(rules),
      },
      maintenanceSourceModel: { findMany: jest.fn().mockResolvedValue(sourceModels) },
      maintenanceRecord: { findMany: jest.fn().mockResolvedValue(records) },
      maintenanceSchedule: { upsert: jest.fn().mockResolvedValue({}) },
      $transaction: jest.fn().mockResolvedValue(undefined),
    },
  });
  const source = { sourceReference: 'Panduan', sourceVersion: 'v1', vehicleCategory: 'matic', brand: 'Honda', model: 'Vario 125', coolingType: 'liquid' };
  const rule = (over: Record<string, unknown>) => ({
    id: 'r', componentId: 'c-oil', component: { id: 'c-oil', code: 'engine-oil', name: 'Oli mesin', groupName: 'Mesin', description: null },
    task: 'replace', scheduleKind: 'recurring', vehicleCategory: 'matic', sourceReference: 'Panduan', sourceVersion: 'v1', sourceNote: 'n',
    brand: null, model: null, coolingType: null, usageCondition: null, intervalKm: 2000, intervalKmMax: 4000, intervalMonths: null, intervalMonthsMax: null, atKm: null, signsText: null,
    ...over,
  });

  it('a motor kopling gets "belum dapat dihitung", not matic rules', async () => {
    const p = prisma(motor({ category: 'manual_clutch', brand: 'Honda', model: 'CB150R' }), { any: 28, matic: 28 }, [], []);
    const result: any = await new ScheduleService(p as any).listForMotorcycle('u', 'm1');
    expect(result).toMatchObject({ reliable: false, coverage: 'category_without_data', schedules: [] });
    expect(result.message).toContain('motor kopling');
    expect(p.db.maintenanceRule.findMany).not.toHaveBeenCalled();
  });

  it('a matic model outside the source is not covered', async () => {
    const p = prisma(motor({ model: 'Mio Z', brand: 'Yamaha' }), { any: 28, matic: 28 }, [source], []);
    const result: any = await new ScheduleService(p as any).listForMotorcycle('u', 'm1');
    expect(result).toMatchObject({ reliable: false, coverage: 'model_not_covered' });
  });

  it('a covered matic gets due status from its last matching service, coolant only for liquid cooling', async () => {
    const records = [{ id: 'rec', type: 'maintenance', performedAt: new Date('2026-01-01'), odometerValue: 10000, createdAt: new Date('2026-01-01'), items: [{ componentId: 'c-oil', task: 'replace' }] }];
    const rules = [
      rule({ id: 'oil' }),
      rule({ id: 'coolant', componentId: 'c-cool', component: { id: 'c-cool', code: 'cooling-system', name: 'Coolant', groupName: 'Pendingin' }, coolingType: 'liquid' }),
      rule({ id: 'bearing', componentId: 'c-b', scheduleKind: 'symptom', intervalKm: null, intervalKmMax: null }),
    ];
    const liquid: any = await new ScheduleService(prisma(motor({}), { any: 3, matic: 3 }, [source], rules, records) as any).listForMotorcycle('u', 'm1');
    expect(liquid.coverage).toBe('covered');
    expect(liquid.schedules.find((s: any) => s.ruleId === 'oil')).toMatchObject({ status: 'due', dueOdometer: 12000, overdueOdometer: 14000, taskLabel: 'Ganti' });
    expect(liquid.schedules.find((s: any) => s.ruleId === 'coolant').status).toBe('unknown');
    expect(liquid.symptomChecks.map((s: any) => s.ruleId)).toEqual(['bearing']);

    const air: any = await new ScheduleService(prisma(motor({}), { any: 3, matic: 3 }, [{ ...source, coolingType: 'air' }], rules, records) as any).listForMotorcycle('u', 'm1');
    expect(air.schedules.some((s: any) => s.ruleId === 'coolant')).toBe(false);
  });
});
