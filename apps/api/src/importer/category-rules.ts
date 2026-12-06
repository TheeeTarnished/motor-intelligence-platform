import { Prisma } from '@prisma/client';
import { z } from 'zod';
import { SEVERE_USAGE_CONDITIONS } from '../common/usage-profiles';

export const VEHICLE_CATEGORIES = ['matic', 'manual_non_clutch', 'manual_clutch'] as const;
export const MAINTENANCE_TASKS = ['inspect', 'clean', 'adjust', 'replace', 'service'] as const;
export const SCHEDULE_KINDS = ['recurring', 'once', 'symptom', 'conditional'] as const;
export const COOLING_TYPES = ['air', 'liquid'] as const;
export const FUEL_SYSTEMS = ['fi', 'carburetor'] as const;
const BRAKE_TYPE = z.enum(['disc', 'drum']);

/** Motor facts a rule needs; unknown facts turn the rule into a note instead of a guessed schedule. */
export const ruleRequiresSchema = z.object({
  fuelSystem: z.enum(FUEL_SYSTEMS).optional(),
  frontBrakeType: BRAKE_TYPE.optional(),
  rearBrakeType: BRAKE_TYPE.optional(),
  anyBrakeType: BRAKE_TYPE.optional(),
  clutchType: z.enum(['cable', 'hydraulic']).optional(),
}).strict().refine((r) => Object.keys(r).length > 0, { message: 'requires must name at least one fact' });
export type RuleRequires = z.infer<typeof ruleRequiresSchema>;

const positive = z.number().int().positive();

const ruleSchema = z.object({
  componentCode: z.string().trim().min(1).max(50),
  task: z.enum(MAINTENANCE_TASKS),
  schedule: z.enum(SCHEDULE_KINDS),
  coolingType: z.enum(COOLING_TYPES).optional(),
  usageCondition: z.enum(SEVERE_USAGE_CONDITIONS as [string, ...string[]]).optional(),
  requires: ruleRequiresSchema.optional(),
  // Optional narrowing below the category; empty = every covered model of the category.
  brand: z.string().trim().min(1).max(100).optional(),
  model: z.string().trim().min(1).max(100).optional(),
  intervalKmMin: positive.optional(),
  intervalKmMax: positive.optional(),
  intervalMonthsMin: positive.optional(),
  intervalMonthsMax: positive.optional(),
  atKm: positive.optional(),
  signs: z.string().trim().min(1).max(2000).optional(),
  sourceNote: z.string().trim().min(1).max(2000),
}).strict()
  .refine((r) => r.schedule !== 'recurring' || r.intervalKmMin || r.intervalMonthsMin, { message: 'A recurring rule needs a km or month interval' })
  .refine((r) => r.schedule !== 'once' || r.atKm, { message: 'A one-time rule needs atKm' })
  .refine((r) => !r.intervalKmMin || !r.intervalKmMax || r.intervalKmMin <= r.intervalKmMax, { message: 'intervalKmMin must not exceed intervalKmMax' })
  .refine((r) => !r.intervalMonthsMin || !r.intervalMonthsMax || r.intervalMonthsMin <= r.intervalMonthsMax, { message: 'intervalMonthsMin must not exceed intervalMonthsMax' })
  .refine((r) => !r.model || r.brand, { message: 'model needs brand' });

/** Import file for one vehicle category (e.g. docs/data/matic-maintenance-v1.json). */
export const categoryRuleFileSchema = z.object({
  sourceReference: z.string().trim().min(1).max(1000),
  sourceDocument: z.string().optional(),
  sourceVersion: z.string().trim().min(1).max(100),
  vehicleCategory: z.enum(VEHICLE_CATEGORIES),
  notes: z.array(z.string()).optional(),
  models: z.array(z.object({
    brand: z.string().trim().min(1).max(100),
    model: z.string().trim().min(1).max(100),
    sourceName: z.string().trim().max(150).optional(),
    engineCc: positive.nullable().optional(),
    coolingType: z.enum(COOLING_TYPES).nullable().optional(),
    fuelSystem: z.enum(FUEL_SYSTEMS).nullable().optional(),
  }).strict()).min(1),
  excludedModels: z.array(z.object({ brand: z.string(), model: z.string(), reason: z.string() }).strict()).optional(),
  components: z.array(z.object({
    code: z.string().trim().min(1).max(50),
    name: z.string().trim().min(1).max(100),
    group: z.string().trim().min(1).max(50),
    description: z.string().trim().min(1).max(500),
    coolingTypes: z.array(z.enum(COOLING_TYPES)).optional(),
  }).strict()),
  rules: z.array(ruleSchema).min(1),
  selfChecks: z.array(z.object({ code: z.string(), label: z.string(), guidance: z.string() }).strict()).optional(),
}).strict();

export type CategoryRuleFile = z.infer<typeof categoryRuleFileSchema>;

/**
 * Imports a category file atomically. Re-running the same version is idempotent; a new version
 * deactivates the previous version's rules and covered models of the same source and category
 * (never deletes, so existing schedules and history stay traceable).
 * Existing components keep their name/category/code (history and AI diagnostics depend on them);
 * only empty description/group are filled in.
 */
export async function importCategoryRules(prisma: any, file: CategoryRuleFile) {
  const componentCodes = new Set(file.components.map((c) => c.code));
  const missing = file.rules.map((r) => r.componentCode).filter((code) => !componentCodes.has(code));
  if (missing.length) throw new Error(`Rules reference components not listed in the file: ${[...new Set(missing)].join(', ')}`);

  return prisma.$transaction(async (tx: any) => {
    let componentsCreated = 0;
    const componentIdByCode = new Map<string, string>();
    for (const c of file.components) {
      const applicability = {
        categories: [file.vehicleCategory],
        ...(c.coolingTypes ? { coolingTypes: c.coolingTypes } : {}),
      };
      const existing = await tx.component.findUnique({ where: { code: c.code } });
      if (existing) {
        await tx.component.update({
          where: { id: existing.id },
          data: {
            description: existing.description ?? c.description,
            groupName: existing.groupName ?? c.group,
            ...widenedApplicability(existing.applicability, file.vehicleCategory, c.coolingTypes),
          },
        });
        componentIdByCode.set(c.code, existing.id);
      } else {
        const created = await tx.component.create({
          data: { code: c.code, name: c.name, category: c.group, groupName: c.group, description: c.description, applicability, isActive: true },
        });
        componentIdByCode.set(c.code, created.id);
        componentsCreated += 1;
      }
    }

    const scope = { sourceReference: file.sourceReference, vehicleCategory: file.vehicleCategory };
    await tx.maintenanceRule.updateMany({ where: { ...scope, sourceVersion: { not: file.sourceVersion }, isActive: true }, data: { isActive: false } });
    await tx.maintenanceSourceModel.updateMany({ where: { ...scope, sourceVersion: { not: file.sourceVersion }, isActive: true }, data: { isActive: false } });

    for (const m of file.models) {
      const key = { sourceVersion: file.sourceVersion, vehicleCategory: file.vehicleCategory, brand: m.brand, model: m.model };
      const data = { sourceReference: file.sourceReference, sourceName: m.sourceName ?? null, engineCc: m.engineCc ?? null, coolingType: m.coolingType ?? null, fuelSystem: m.fuelSystem ?? null, isActive: true };
      await tx.maintenanceSourceModel.upsert({
        where: { sourceVersion_vehicleCategory_brand_model: key },
        create: { ...key, ...data },
        update: data,
      });
    }

    let rulesCreated = 0;
    let rulesUpdated = 0;
    for (const r of file.rules) {
      const identity = {
        ...scope,
        sourceVersion: file.sourceVersion,
        componentId: componentIdByCode.get(r.componentCode)!,
        task: r.task,
        scheduleKind: r.schedule,
        coolingType: r.coolingType ?? null,
        usageCondition: r.usageCondition ?? null,
        brand: r.brand ?? null,
        model: r.model ?? null,
        intervalKm: r.intervalKmMin ?? null,
        intervalKmMax: r.intervalKmMax ?? r.intervalKmMin ?? null,
        intervalMonths: r.intervalMonthsMin ?? null,
        intervalMonthsMax: r.intervalMonthsMax ?? r.intervalMonthsMin ?? null,
        atKm: r.atKm ?? null,
      };
      const existing = await tx.maintenanceRule.findFirst({ where: identity, select: { id: true } });
      if (existing) {
        await tx.maintenanceRule.update({ where: { id: existing.id }, data: { sourceNote: r.sourceNote, signsText: r.signs ?? null, requires: r.requires ?? Prisma.DbNull, isActive: true } });
        rulesUpdated += 1;
      } else {
        await tx.maintenanceRule.create({ data: { ...identity, sourceNote: r.sourceNote, signsText: r.signs ?? null, requires: r.requires ?? Prisma.DbNull, isActive: true } });
        rulesCreated += 1;
      }
    }
    return { componentsCreated, models: file.models.length, rulesCreated, rulesUpdated };
  });
}

/**
 * A part already limited to some categories (e.g. created by the matic import) becomes visible to this
 * category too. Parts with no category limit stay unlimited; cooling limits are only added, never removed.
 */
export function widenedApplicability(current: unknown, category: string, coolingTypes?: readonly string[]) {
  const existing = current && typeof current === 'object' && !Array.isArray(current) ? { ...(current as Record<string, unknown>) } : null;
  if (!existing) return coolingTypes ? { applicability: { coolingTypes: [...coolingTypes] } } : {};
  let changed = false;
  const categories = existing.categories;
  if (Array.isArray(categories) && categories.length && !categories.includes(category)) {
    existing.categories = [...categories, category];
    changed = true;
  }
  return changed ? { applicability: existing } : {};
}
