import { importMaintenanceRules } from './import-maintenance-rules';
import { maintenanceRuleImportFileSchema } from './rules.schema';

const validRule = {
  componentCode: 'ENGINE_OIL',
  brand: 'Honda',
  model: 'Vario 160',
  productionYearFrom: 2023,
  productionYearTo: 2025,
  variant: null,
  intervalKm: 4000,
  intervalDays: null,
  intervalMonths: 6,
  sourceReference: 'https://example.test/manual',
  sourceVersion: '2025-01',
  sourceNote: 'Official owner manual',
};

function inMemoryPrisma() {
  const rows: any[] = [];
  let nextId = 1;
  const tx = {
    component: { findMany: jest.fn().mockResolvedValue([{ id: 'component-1', code: 'ENGINE_OIL' }]) },
    maintenanceRule: {
      findFirst: jest.fn(async ({ where }: { where: Record<string, unknown> }) =>
        rows.find((row) => Object.entries(where).every(([key, value]) => row[key] === value)) || null),
      create: jest.fn(async ({ data }: { data: Record<string, unknown> }) => {
        const row = { id: `rule-${nextId++}`, ...data };
        rows.push(row);
        return row;
      }),
      update: jest.fn(async ({ where, data }: { where: { id: string }; data: Record<string, unknown> }) => {
        const row = rows.find((item) => item.id === where.id);
        Object.assign(row, data);
        return row;
      }),
    },
  };
  return {
    rows,
    tx,
    prisma: { $transaction: jest.fn((callback: (client: typeof tx) => unknown) => callback(tx)) },
  };
}

describe('maintenance rule importer', () => {
  it('requires sourceReference and sourceVersion in input', () => {
    expect(() => maintenanceRuleImportFileSchema.parse({
      sourceProfileVersion: 'v1',
      rules: [{ ...validRule, sourceReference: undefined }],
    })).toThrow();
    expect(() => maintenanceRuleImportFileSchema.parse({
      sourceProfileVersion: 'v1',
      rules: [{ ...validRule, sourceVersion: undefined }],
    })).toThrow();
  });

  it('re-imports identical rules idempotently using exact nullable identity and only updates metadata', async () => {
    const { prisma, rows, tx } = inMemoryPrisma();
    const parsed = maintenanceRuleImportFileSchema.parse({ sourceProfileVersion: 'v1', rules: [validRule] });

    expect(await importMaintenanceRules(prisma, parsed)).toEqual({ created: 1, updated: 0 });
    rows[0].isActive = false;
    expect(await importMaintenanceRules(prisma, {
      ...parsed,
      rules: [{ ...parsed.rules[0], sourceNote: 'Updated source note' }],
    })).toEqual({ created: 0, updated: 1 });

    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({
      intervalKm: 4000,
      intervalMonths: 6,
      sourceNote: 'Updated source note',
      isActive: true,
    });
    expect(tx.maintenanceRule.findFirst).toHaveBeenLastCalledWith({
      where: {
        componentId: 'component-1',
        brand: 'Honda',
        model: 'Vario 160',
        productionYearFrom: 2023,
        productionYearTo: 2025,
        variant: null,
        usageCondition: null,
        intervalKm: 4000,
        intervalDays: null,
        intervalMonths: 6,
        sourceReference: validRule.sourceReference,
        sourceVersion: validRule.sourceVersion,
      },
      select: { id: true },
    });
    expect(tx.maintenanceRule.update).toHaveBeenCalledWith({
      where: { id: 'rule-1' },
      data: { sourceNote: 'Updated source note', isActive: true },
    });
  });

  it('creates a distinct rule when an interval changes rather than silently overwriting the sourced interval', async () => {
    const { prisma, rows, tx } = inMemoryPrisma();
    const parsed = maintenanceRuleImportFileSchema.parse({ sourceProfileVersion: 'v1', rules: [validRule] });
    await importMaintenanceRules(prisma, parsed);
    const changedInterval = { ...parsed.rules[0], intervalKm: 5000 };

    expect(await importMaintenanceRules(prisma, { ...parsed, rules: [changedInterval] })).toEqual({ created: 1, updated: 0 });
    expect(rows).toHaveLength(2);
    expect(rows.map((row) => row.intervalKm)).toEqual([4000, 5000]);
    expect(tx.maintenanceRule.update).not.toHaveBeenCalled();
  });
});
