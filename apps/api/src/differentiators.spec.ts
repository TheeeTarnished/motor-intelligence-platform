import { weeklyChecklistFor } from './checklist/weekly-checklist';
import { summarizeCosts } from './maintenance/maintenance.service';
import { calculateCondition, selectRulesForUsageProfile } from './schedule/schedule.service';
import { publicServiceHistory } from './sharing/sharing.service';
import { maintenanceRuleImportFileSchema } from './importer/rules.schema';

describe('usage profile rule selection', () => {
  const standardOil = { id: 'std-oil', componentId: 'oil', usageCondition: null };
  const severeOil = { id: 'flood-oil', componentId: 'oil', usageCondition: 'flood' };
  const standardTyre = { id: 'std-tyre', componentId: 'tyre', usageCondition: null };
  const rules = [standardOil, severeOil, standardTyre];

  it('normal profile uses only standard rules', () => {
    expect(selectRulesForUsageProfile(rules, 'normal').rules.map((r) => r.id)).toEqual(['std-oil', 'std-tyre']);
  });

  it('severe profile swaps in the sourced severe rule per component and keeps standard rules elsewhere', () => {
    const { rules: selected, usageProfileAppliedComponentIds } = selectRulesForUsageProfile(rules, 'flood');
    expect(selected.map((r) => r.id).sort()).toEqual(['flood-oil', 'std-tyre']);
    expect([...usageProfileAppliedComponentIds]).toEqual(['oil']);
  });

  it('severe profile without a sourced severe rule falls back to standard rules unchanged (no multiplier)', () => {
    const { rules: selected, usageProfileAppliedComponentIds } = selectRulesForUsageProfile(rules, 'rough_road');
    expect(selected.map((r) => r.id)).toEqual(['std-oil', 'std-tyre']);
    expect(usageProfileAppliedComponentIds.size).toBe(0);
  });

  it('importer only accepts known severe-use conditions', () => {
    const base = {
      componentCode: 'engine-oil', brand: 'Honda', model: 'Vario 160', productionYearFrom: 2023, productionYearTo: 2025,
      intervalKm: 1, sourceReference: 'manual', sourceVersion: 'v', sourceNote: 'p. 1',
    };
    expect(() => maintenanceRuleImportFileSchema.parse({ sourceProfileVersion: 'v', rules: [{ ...base, usageCondition: 'flood' }] })).not.toThrow();
    expect(() => maintenanceRuleImportFileSchema.parse({ sourceProfileVersion: 'v', rules: [{ ...base, usageCondition: 'normal' }] })).toThrow();
  });
});

describe('component condition', () => {
  const lastService = { id: 'r', performedAt: new Date('2026-01-01T00:00:00Z'), odometerValue: 10000 };
  const now = new Date('2026-01-31T00:00:00Z');

  it('uses the larger of km and time consumption', () => {
    // 1000 of 4000 km = 25%; 30 of 60 days = 50% -> 50% remaining
    const dueDate = new Date('2026-03-02T00:00:00Z');
    expect(calculateCondition({ intervalKm: 4000 }, lastService, 11000, dueDate, now)).toEqual({ conditionPercent: 50, remainingKm: 3000, remainingDays: 30 });
  });

  it('clamps at 0 and reports negative remaining km when overdue', () => {
    expect(calculateCondition({ intervalKm: 4000 }, lastService, 15000, null, now)).toEqual({ conditionPercent: 0, remainingKm: -1000, remainingDays: null });
  });

  it('is unknown without a service baseline', () => {
    expect(calculateCondition({ intervalKm: 4000 }, null, 15000, null, now)).toEqual({ conditionPercent: null, remainingKm: null, remainingDays: null });
  });
});

describe('cost summary', () => {
  it('totals by month/year/type from own records and averages over covered months', () => {
    const summary = summarizeCosts([
      { performedAt: new Date('2026-01-10T00:00:00Z'), cost: '50000.00', type: 'maintenance' },
      { performedAt: new Date('2026-03-05T00:00:00Z'), cost: 150000, type: 'replacement' },
      { performedAt: new Date('2026-03-20T00:00:00Z'), cost: null, type: 'maintenance' },
    ], new Date('2026-04-15T00:00:00Z'));
    expect(summary.total).toBe(200000);
    expect(summary.pricedRecordCount).toBe(2);
    expect(summary.byMonth).toEqual([{ month: '2026-03', total: 150000 }, { month: '2026-01', total: 50000 }]);
    expect(summary.byYear).toEqual([{ year: '2026', total: 200000 }]);
    expect(summary.estimate).toEqual({ averagePerMonth: 50000, monthsCovered: 4, basis: 'own_history_average' });
  });

  it('has no estimate without priced history', () => {
    expect(summarizeCosts([]).estimate).toBeNull();
  });
});

describe('weekly checklist', () => {
  it('includes chain only for chain-driven motorcycles', () => {
    expect(weeklyChecklistFor({ driveType: 'chain' }).map((i) => i.code)).toContain('chain');
    expect(weeklyChecklistFor({ driveType: 'belt' }).map((i) => i.code)).not.toContain('chain');
    expect(weeklyChecklistFor({ driveType: null }).map((i) => i.code)).toEqual(['tires', 'lights', 'brakes', 'engine-oil']);
  });
});

describe('public service history', () => {
  it('omits owner, plate, notes, and cost', () => {
    const output = publicServiceHistory(
      { brand: 'Honda', model: 'Vario 160', productionYear: 2024, licensePlate: 'B 1234 XYZ', ownerId: 'u1', currentOdometer: 9000 },
      [{ performedAt: new Date('2026-01-01'), type: 'maintenance', cost: 50000, notes: 'call me 0812', workshopName: 'AHASS', items: [{ itemName: 'Oli', action: 'replace', notes: 'x' }] }],
      new Date('2026-02-01'),
    );
    const json = JSON.stringify(output);
    expect(json).not.toContain('B 1234 XYZ');
    expect(json).not.toContain('u1');
    expect(json).not.toContain('0812');
    expect(json).not.toContain('50000');
    expect(output.records[0].items).toEqual([{ itemName: 'Oli', action: 'replace' }]);
  });
});

describe('service proof photos', () => {
  // eslint-disable-next-line @typescript-eslint/no-var-requires
  const { detectImageType } = require('./photos/photos.service');
  it('detects allowed image types from bytes, not from the declared MIME type', () => {
    expect(detectImageType(Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00]))).toBe('image/jpeg');
    expect(detectImageType(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00]))).toBe('image/png');
    expect(detectImageType(Buffer.concat([Buffer.from('RIFF'), Buffer.alloc(4), Buffer.from('WEBP')]))).toBe('image/webp');
    expect(detectImageType(Buffer.from('<svg xmlns="http://www.w3.org/2000/svg"></svg>'))).toBeNull();
    expect(detectImageType(Buffer.from('%PDF-1.7'))).toBeNull();
  });
});

describe('service history PDF', () => {
  // eslint-disable-next-line @typescript-eslint/no-var-requires
  const { renderServiceHistoryPdf } = require('./sharing/service-history-pdf');
  it('renders a PDF without personal data', async () => {
    const history = publicServiceHistory(
      { brand: 'Honda', model: 'Vario 160', productionYear: 2024, licensePlate: 'B 1234 XYZ', currentOdometer: 9000 },
      [{ performedAt: new Date('2026-01-01'), type: 'maintenance', odometerValue: 8000, items: [{ itemName: 'Oli mesin', action: 'replace' }] }],
      null,
    );
    const pdf: Buffer = await renderServiceHistoryPdf(history);
    expect(pdf.subarray(0, 5).toString()).toBe('%PDF-');
    expect(pdf.length).toBeGreaterThan(500);
  });
});
