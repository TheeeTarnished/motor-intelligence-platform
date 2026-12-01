/**
 * Validation Schemas
 * Zod schemas for all API request/response validation
 */

import { z } from 'zod';
import { VALIDATION, USER_ROLES } from '@/config/constants';

// ============ AUTH SCHEMAS ============

export const registerSchema = z.object({
  name: z
    .string()
    .min(VALIDATION.NAME_MIN_LENGTH, 'Name too short')
    .max(VALIDATION.NAME_MAX_LENGTH, 'Name too long'),
  email: z.string().email('Invalid email address'),
  password: z
    .string()
    .min(VALIDATION.PASSWORD_MIN_LENGTH, 'Password too short')
    .max(VALIDATION.PASSWORD_MAX_LENGTH, 'Password too long'),
});

export const loginSchema = z.object({
  email: z.string().email('Invalid email address'),
  password: z.string().min(1, 'Password required'),
});

export type RegisterInput = z.infer<typeof registerSchema>;
export type LoginInput = z.infer<typeof loginSchema>;

// ============ USER SCHEMAS ============

export const updateProfileSchema = z.object({
  name: z
    .string()
    .min(VALIDATION.NAME_MIN_LENGTH)
    .max(VALIDATION.NAME_MAX_LENGTH)
    .optional(),
  email: z.string().email().optional(),
});

export type UpdateProfileInput = z.infer<typeof updateProfileSchema>;

// ============ MOTORCYCLE SCHEMAS ============

export const createMotorcycleSchema = z.object({
  brand: z.string().min(1, 'Brand required').max(100),
  model: z
    .string()
    .min(1, 'Model required')
    .max(VALIDATION.MOTORCYCLE_MODEL_MAX_LENGTH),
  productionYear: z
    .number()
    .int()
    .min(1885, 'Invalid year')
    .max(new Date().getFullYear() + 1, 'Year in future'),
  licensePlate: z.string().max(20).optional().or(z.literal('')),
  currentOdometer: z
    .number()
    .int()
    .min(0, 'Odometer cannot be negative')
    .default(0),
});

export const updateMotorcycleSchema = createMotorcycleSchema.partial();

export type CreateMotorcycleInput = z.infer<
  typeof createMotorcycleSchema
>;
export type UpdateMotorcycleInput = z.infer<
  typeof updateMotorcycleSchema
>;

// ============ ODOMETER SCHEMAS ============

export const createOdometerLogSchema = z.object({
  odometerValue: z
    .number()
    .int()
    .min(0, 'Odometer cannot be negative'),
  recordedAt: z.string().datetime(),
  note: z
    .string()
    .max(VALIDATION.NOTE_MAX_LENGTH)
    .optional()
    .or(z.literal('')),
});

export type CreateOdometerLogInput = z.infer<
  typeof createOdometerLogSchema
>;

// ============ MAINTENANCE SCHEMAS ============

export const maintenanceItemSchema = z.object({
  itemName: z.string().min(1, 'Item name required').max(100),
  action: z.string().min(1, 'Action required').max(100),
  notes: z
    .string()
    .max(VALIDATION.NOTE_MAX_LENGTH)
    .optional()
    .or(z.literal('')),
});

export const createMaintenanceRecordSchema = z.object({
  performedAt: z.string().datetime(),
  odometerValue: z
    .number()
    .int()
    .min(0)
    .optional()
    .nullable(),
  workshopName: z.string().max(100).optional().or(z.literal('')),
  cost: z.number().min(0).optional().nullable(),
  notes: z
    .string()
    .max(VALIDATION.NOTE_MAX_LENGTH)
    .optional()
    .or(z.literal('')),
  items: z.array(maintenanceItemSchema).min(1, 'At least one item required'),
});

export type MaintenanceItemInput = z.infer<typeof maintenanceItemSchema>;
export type CreateMaintenanceRecordInput = z.infer<
  typeof createMaintenanceRecordSchema
>;

// ============ INSPECTION SCHEMAS ============

export const inspectionItemSchema = z.object({
  itemName: z.string().min(1).max(100),
  result: z.enum(['good', 'warning', 'bad']),
  notes: z
    .string()
    .max(VALIDATION.NOTE_MAX_LENGTH)
    .optional()
    .or(z.literal('')),
});

export const createInspectionSchema = z.object({
  inspectedAt: z.string().datetime(),
  odometerValue: z
    .number()
    .int()
    .min(0)
    .optional()
    .nullable(),
  notes: z
    .string()
    .max(VALIDATION.NOTE_MAX_LENGTH)
    .optional()
    .or(z.literal('')),
  items: z.array(inspectionItemSchema).min(1),
});

export type InspectionItemInput = z.infer<typeof inspectionItemSchema>;
export type CreateInspectionInput = z.infer<typeof createInspectionSchema>;

// ============ ADMIN SCHEMAS ============

export const createComponentSchema = z.object({
  name: z.string().min(1).max(100),
  category: z.string().min(1).max(50),
  description: z.string().max(500).optional(),
  isActive: z.boolean().default(true),
});

export const updateComponentSchema = createComponentSchema.partial();

export type CreateComponentInput = z.infer<typeof createComponentSchema>;
export type UpdateComponentInput = z.infer<
  typeof updateComponentSchema
>;

export const createMaintenanceRuleSchema = z.object({
  componentId: z.string().uuid(),
  intervalKm: z
    .number()
    .int()
    .min(0)
    .optional()
    .nullable(),
  intervalDays: z
    .number()
    .int()
    .min(0)
    .optional()
    .nullable(),
  reminderThreshold: z.number().int().min(0).default(10),
  sourceNote: z.string().max(500),
  isActive: z.boolean().default(true),
});

export const updateMaintenanceRuleSchema =
  createMaintenanceRuleSchema.partial();

export type CreateMaintenanceRuleInput = z.infer<
  typeof createMaintenanceRuleSchema
>;
export type UpdateMaintenanceRuleInput = z.infer<
  typeof updateMaintenanceRuleSchema
>;

// ============ PAGINATION SCHEMAS ============

export const paginationSchema = z.object({
  page: z
    .number()
    .int()
    .min(1)
    .default(1),
  limit: z
    .number()
    .int()
    .min(1)
    .max(100)
    .default(20),
});

export type PaginationInput = z.infer<typeof paginationSchema>;

// ============ HELPER FUNCTIONS ============

export function validateInput<T>(schema: z.ZodSchema<T>, data: unknown): T {
  return schema.parse(data);
}

export function validateInputSafe<T>(
  schema: z.ZodSchema<T>,
  data: unknown,
): { success: boolean; data?: T; error?: string } {
  const result = schema.safeParse(data);
  if (!result.success) {
    return {
      success: false,
      error: result.error.errors[0].message,
    };
  }
  return { success: true, data: result.data };
}
