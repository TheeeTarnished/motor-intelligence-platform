import { z } from 'zod';
import { SEVERE_USAGE_CONDITIONS } from '../common/usage-profiles';

export const maintenanceRuleImportSchema = z.object({
  componentCode: z.string().trim().min(1).max(50),
  brand: z.string().trim().min(1).max(100),
  model: z.string().trim().min(1).max(100),
  productionYearFrom: z.number().int().min(1885),
  productionYearTo: z.number().int().min(1885),
  variant: z.string().trim().min(1).max(100).nullable().optional(),
  // Only for rules the manual states for severe use; omit/null for the standard schedule.
  usageCondition: z.enum(SEVERE_USAGE_CONDITIONS as [string, ...string[]]).nullable().optional(),
  intervalKm: z.number().int().positive().nullable().optional(),
  intervalDays: z.number().int().positive().nullable().optional(),
  intervalMonths: z.number().int().positive().nullable().optional(),
  reminderThreshold: z.number().int().nonnegative().nullable().optional(),
  sourceReference: z.string().trim().min(1).max(1000),
  sourceVersion: z.string().trim().min(1).max(100),
  sourceNote: z.string().trim().min(1).max(2000),
}).refine((rule) => (rule.intervalKm ?? 0) > 0 || (rule.intervalDays ?? 0) > 0 || (rule.intervalMonths ?? 0) > 0, { message: 'At least one maintenance interval is required' })
  .refine((rule) => rule.productionYearFrom <= rule.productionYearTo, { message: 'productionYearFrom must not exceed productionYearTo' });

export const maintenanceRuleImportFileSchema = z.object({
  sourceProfileVersion: z.string().trim().min(1),
  rules: z.array(maintenanceRuleImportSchema),
});
