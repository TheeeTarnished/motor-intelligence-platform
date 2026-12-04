import { calculateDuePoint, matchingSourcedProfileRules, ScheduleService, ruleMatchesMakeModelYear, ruleMatchesProfile } from './schedule.service';

describe('maintenance schedule profile and due status', () => {
  const motorcycle = { brand: 'Honda', model: 'Vario 160', productionYear: 2024, variant: 'ABS' };
  const sourcedRule = {
    brand: 'Honda', model: 'Vario 160', productionYearFrom: 2023, productionYearTo: 2025,
    variant: 'ABS', sourceReference: 'manual.pdf', sourceVersion: '2025',
  };

  it('requires source, exact brand/model, model year bounds, and exact known variant', () => {
    expect(ruleMatchesProfile(sourcedRule, motorcycle)).toBe(true);
    expect(ruleMatchesProfile({ ...sourcedRule, sourceVersion: null }, motorcycle)).toBe(false);
    expect(ruleMatchesProfile({ ...sourcedRule, brand: null }, motorcycle)).toBe(false);
    expect(ruleMatchesProfile({ ...sourcedRule, model: null }, motorcycle)).toBe(false);
    expect(ruleMatchesProfile({ ...sourcedRule, productionYearFrom: 2024, productionYearTo: null }, motorcycle)).toBe(false);
    expect(ruleMatchesProfile({ ...sourcedRule, productionYearFrom: null, productionYearTo: 2025 }, motorcycle)).toBe(false);
    expect(ruleMatchesProfile({ ...sourcedRule, variant: 'CBS' }, motorcycle)).toBe(false);
  });

  it('can match the sourced make/model/year profile but requires exact nullable variant matching', () => {
    expect(ruleMatchesMakeModelYear(sourcedRule, motorcycle)).toBe(true);
    expect(ruleMatchesProfile(sourcedRule, { ...motorcycle, variant: null })).toBe(false);
    expect(ruleMatchesProfile({ ...sourcedRule, variant: null }, { ...motorcycle, variant: null })).toBe(true);
  });

  it('does not fall back to generic variant rules when a make/model/year profile lists variants but motorcycle variant is unknown', () => {
    expect(matchingSourcedProfileRules([
      sourcedRule,
      { ...sourcedRule, variant: null },
    ], { ...motorcycle, variant: null })).toEqual([]);
    expect(matchingSourcedProfileRules([{ ...sourcedRule, variant: null }], { ...motorcycle, variant: null }))
      .toEqual([{ ...sourcedRule, variant: null }]);
  });

  it('does not classify arbitrary near-due intervals as due', () => {
    const service = new ScheduleService({} as any);
    const now = new Date('2026-01-01T00:00:00.000Z');
    expect(service.calculateDueStatus(9500, 10000, null, now)).toBe('upcoming');
    expect(service.calculateDueStatus(10000, 10000, null, now)).toBe('overdue');
    expect(service.calculateDueStatus(0, null, new Date('2026-01-20T00:00:00.000Z'), now)).toBe('upcoming');
    expect(service.calculateDueStatus(0, null, now, now)).toBe('overdue');
  });

  it('calculates the due point from the last service and assumes nothing without one', () => {
    const lastService = { id: 'rec', performedAt: new Date('2026-01-31T00:00:00.000Z'), odometerValue: 12000 };
    expect(calculateDuePoint({ intervalKm: 4000 }, null)).toEqual({ dueOdometer: null, dueDate: null });
    expect(calculateDuePoint({ intervalKm: 4000 }, lastService)).toEqual({ dueOdometer: 16000, dueDate: null });
    expect(calculateDuePoint({ intervalKm: 4000 }, { ...lastService, odometerValue: null })).toEqual({ dueOdometer: null, dueDate: null });
    expect(calculateDuePoint({ intervalMonths: 1 }, lastService).dueDate).toEqual(new Date('2026-02-28T00:00:00.000Z'));
    // When both day and month intervals exist, the earlier one applies.
    expect(calculateDuePoint({ intervalDays: 10, intervalMonths: 1 }, lastService).dueDate).toEqual(new Date('2026-02-10T00:00:00.000Z'));
  });

  it('stores a schedule per sourced rule from the latest service of that component', async () => {
    const rule = { id: 'rule-oil', componentId: 'oil', intervalKm: 4000, isActive: true, ...sourcedRule, component: { name: 'Oli mesin' } };
    const upsert = jest.fn().mockResolvedValue({});
    const prisma = {
      db: {
        motorcycle: { findFirst: jest.fn().mockResolvedValue({ ...motorcycle, currentOdometer: 16500 }) },
        maintenanceRule: { count: jest.fn().mockResolvedValue(0), findMany: jest.fn().mockResolvedValue([rule]) },
        component: { findMany: jest.fn().mockResolvedValue([{ id: 'oil', isActive: true, applicability: null }]) },
        maintenanceRecord: { findMany: jest.fn().mockResolvedValue([
          { id: 'other', performedAt: new Date('2026-03-01'), odometerValue: 15000, items: [{ componentId: 'tyre' }] },
          { id: 'rec-oil', performedAt: new Date('2026-01-01'), odometerValue: 12000, items: [{ componentId: 'oil' }] },
        ]) },
        maintenanceSchedule: {
          upsert,
          findMany: jest.fn().mockResolvedValue([{ ruleId: 'rule-oil', dueOdometer: 16000, dueDate: null, rule }]),
        },
        $transaction: jest.fn().mockResolvedValue(undefined),
      },
    };
    const service = new ScheduleService(prisma as any);
    const response = await service.listForMotorcycle('owner', 'motorcycle');
    expect(upsert).toHaveBeenCalledWith(expect.objectContaining({
      where: { motorcycleId_ruleId: { motorcycleId: 'motorcycle', ruleId: 'rule-oil' } },
      update: expect.objectContaining({ lastRecordId: 'rec-oil', dueOdometer: 16000, dueDate: null, status: 'overdue' }),
    }));
    expect(response.reliable).toBe(true);
    expect(response.schedules[0]).toEqual(expect.objectContaining({ dueStatus: 'overdue', source: { reference: 'manual.pdf', version: '2025' } }));
  });

  it('returns no reliable profile if there are no sourced exact profile rules', async () => {
    const prisma = {
      db: {
        motorcycle: { findFirst: jest.fn().mockResolvedValue(motorcycle) },
        maintenanceRule: { count: jest.fn().mockResolvedValue(0), findMany: jest.fn().mockResolvedValue([{ id: "generic", ...sourcedRule, brand: null }]) },
      },
    };
    const service = new ScheduleService(prisma as any);
    await expect(service.listForMotorcycle('owner', 'motorcycle'))
      .resolves.toEqual(expect.objectContaining({ reliable: false, schedules: [], message: expect.stringContaining('Belum ada data bersumber') }));
  });
});
