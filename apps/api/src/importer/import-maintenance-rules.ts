import 'reflect-metadata';
import { PrismaClient } from '@prisma/client';
import { readFile } from 'fs/promises';
import { z } from 'zod';
import { maintenanceRuleImportFileSchema } from './rules.schema';
import { categoryRuleFileSchema, importCategoryRules } from './category-rules';

type MaintenanceRuleImportFile = z.infer<typeof maintenanceRuleImportFileSchema>;
type RuleInput = MaintenanceRuleImportFile['rules'][number];

function nullable<T>(value: T | null | undefined): T | null {
  return value ?? null;
}

export function maintenanceRuleIdentity(rule: RuleInput, componentId: string) {
  return {
    componentId,
    brand: nullable(rule.brand),
    model: nullable(rule.model),
    productionYearFrom: nullable(rule.productionYearFrom),
    productionYearTo: nullable(rule.productionYearTo),
    variant: nullable(rule.variant),
    usageCondition: nullable(rule.usageCondition),
    intervalKm: nullable(rule.intervalKm),
    intervalDays: nullable(rule.intervalDays),
    intervalMonths: nullable(rule.intervalMonths),
    sourceReference: rule.sourceReference,
    sourceVersion: rule.sourceVersion,
  };
}

/** Import rules atomically. Matching uses equality for nullable fields to avoid PostgreSQL NULL uniqueness gaps. */
export async function importMaintenanceRules(prisma: any, parsed: MaintenanceRuleImportFile) {
  return prisma.$transaction(async (tx: any) => {
    const components = await tx.component.findMany({ select: { id: true, code: true } });
    const componentByCode = new Map<string, string>(
      components.map((component: { id: string; code: string }) => [component.code.toLowerCase(), component.id]),
    );
    let created = 0;
    let updated = 0;

    for (const rule of parsed.rules) {
      const componentId = componentByCode.get(rule.componentCode.toLowerCase());
      if (!componentId) throw new Error(`Unknown component code: ${rule.componentCode}`);

      const identity = maintenanceRuleIdentity(rule, componentId);
      const existing = await tx.maintenanceRule.findFirst({ where: identity, select: { id: true } });
      if (existing) {
        // Interval fields are part of identity and are intentionally never overwritten here.
        await tx.maintenanceRule.update({
          where: { id: existing.id },
          data: { sourceNote: rule.sourceNote, isActive: true },
        });
        updated += 1;
        continue;
      }

      await tx.maintenanceRule.create({
        data: {
          ...identity,
          reminderThreshold: nullable(rule.reminderThreshold),
          sourceNote: rule.sourceNote,
          isActive: true,
        },
      });
      created += 1;
    }

    return { created, updated };
  });
}

async function main() {
  const filePath = process.argv[2];
  if (!filePath) throw new Error('Usage: npm run import:rules -- <rules.json>');
  const raw = JSON.parse(await readFile(filePath, 'utf8'));
  const prisma = new PrismaClient();
  // Category files (vehicleCategory at the top) use the category importer; older per-model files keep working.
  if (raw && typeof raw === 'object' && 'vehicleCategory' in raw) {
    try {
      const file = categoryRuleFileSchema.parse(raw);
      const result = await importCategoryRules(prisma, file);
      console.log(`Imported ${file.vehicleCategory} rules ${file.sourceVersion}: ${result.rulesCreated} created, ${result.rulesUpdated} updated, ${result.componentsCreated} new components, ${result.models} covered models.`);
    } finally {
      await prisma.$disconnect();
    }
    return;
  }
  const parsed = maintenanceRuleImportFileSchema.parse(raw);
  try {
    const result = await importMaintenanceRules(prisma, parsed);
    console.log(`Imported ${parsed.rules.length} maintenance rules (${result.created} created, ${result.updated} updated; ${parsed.sourceProfileVersion}).`);
  } finally {
    await prisma.$disconnect();
  }
}

if (require.main === module) {
  main().catch((error) => {
    console.error(error instanceof Error ? error.message : 'Import failed');
    process.exitCode = 1;
  });
}
