/**
 * Application Types
 * Centralized TypeScript type definitions
 */

import { USER_ROLES, MAINTENANCE_STATUS } from '@/config/constants';

// ============ USER TYPES ============

export type UserRole = (typeof USER_ROLES)[keyof typeof USER_ROLES];

export interface User {
  id: string;
  name: string;
  email: string;
  role: UserRole;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

export interface UserWithoutPassword extends Omit<User, 'password'> {}

export interface AuthSession {
  user: UserWithoutPassword;
  expiresAt: Date;
}

// ============ MOTORCYCLE TYPES ============

export interface Motorcycle {
  id: string;
  ownerId: string;
  brand: string;
  model: string;
  productionYear: number;
  licensePlate: string | null;
  currentOdometer: number;
  createdAt: Date;
  updatedAt: Date;
}

export interface MotorcycleWithRelations extends Motorcycle {
  owner?: User;
  odometerLogs?: OdometerLog[];
  maintenanceRecords?: MaintenanceRecord[];
  inspections?: Inspection[];
  schedules?: MaintenanceSchedule[];
}

// ============ ODOMETER TYPES ============

export interface OdometerLog {
  id: string;
  motorcycleId: string;
  odometerValue: number;
  recordedAt: Date;
  note: string | null;
  createdAt: Date;
}

// ============ COMPONENT TYPES ============

export interface Component {
  id: string;
  name: string;
  category: string;
  description: string | null;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

// ============ MAINTENANCE TYPES ============

export type MaintenanceStatus = (typeof MAINTENANCE_STATUS)[keyof typeof MAINTENANCE_STATUS];

export interface MaintenanceRule {
  id: string;
  componentId: string;
  intervalKm: number | null;
  intervalDays: number | null;
  reminderThreshold: number;
  sourceNote: string;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

export interface MaintenanceRuleWithComponent extends MaintenanceRule {
  component?: Component;
}

export interface MaintenanceRecord {
  id: string;
  motorcycleId: string;
  performedAt: Date;
  odometerValue: number | null;
  workshopName: string | null;
  cost: number | null;
  notes: string | null;
  createdAt: Date;
}

export interface MaintenanceItem {
  id: string;
  maintenanceRecordId: string;
  componentId: string | null;
  itemName: string;
  action: string;
  notes: string | null;
}

export interface MaintenanceRecordWithItems extends MaintenanceRecord {
  items?: MaintenanceItem[];
}

export interface MaintenanceSchedule {
  id: string;
  motorcycleId: string;
  ruleId: string;
  lastRecordId: string | null;
  dueOdometer: number | null;
  dueDate: Date | null;
  status: MaintenanceStatus;
  createdAt: Date;
  updatedAt: Date;
}

export interface MaintenanceScheduleWithRelations extends MaintenanceSchedule {
  rule?: MaintenanceRuleWithComponent;
  lastRecord?: MaintenanceRecord;
}

// ============ INSPECTION TYPES ============

export interface Inspection {
  id: string;
  motorcycleId: string;
  inspectedAt: Date;
  odometerValue: number | null;
  notes: string | null;
  createdAt: Date;
}

export interface InspectionItem {
  id: string;
  inspectionId: string;
  componentId: string | null;
  itemName: string;
  result: 'good' | 'warning' | 'bad';
  notes: string | null;
}

export interface InspectionWithItems extends Inspection {
  items?: InspectionItem[];
}

// ============ API RESPONSE TYPES ============

export interface ApiResponse<T> {
  success: boolean;
  message?: string;
  data?: T;
  error?: {
    message: string;
    code?: string;
  };
  timestamp: Date;
}

export interface PaginatedResponse<T> {
  data: T[];
  pagination: {
    page: number;
    limit: number;
    total: number;
    pages: number;
  };
}

export interface ApiErrorResponse {
  success: false;
  error: {
    message: string;
    code?: string;
    details?: Record<string, unknown>;
  };
  timestamp: Date;
}

// ============ DASHBOARD TYPES ============

export interface DashboardSummary {
  totalMotorcycles: number;
  totalMaintenanceRecords: number;
  schedulesDue: MaintenanceScheduleWithRelations[];
  recentRecords: MaintenanceRecordWithItems[];
  upcomingSchedules: MaintenanceScheduleWithRelations[];
}

export interface AdminDashboardSummary {
  totalUsers: number;
  totalMotorcycles: number;
  totalMaintenanceRecords: number;
  totalComponents: number;
  totalRules: number;
  activeRules: number;
  overdueSchedules: number;
}

// ============ REQUEST TYPES ============

export interface AuthRequest {
  email: string;
  password: string;
}

export interface CreateMotorcycleRequest {
  brand: string;
  model: string;
  productionYear: number;
  licensePlate?: string;
  currentOdometer?: number;
}

export interface UpdateMotorcycleRequest
  extends Partial<CreateMotorcycleRequest> {}

export interface CreateOdometerLogRequest {
  odometerValue: number;
  recordedAt: string;
  note?: string;
}

export interface CreateMaintenanceRecordRequest {
  performedAt: string;
  odometerValue?: number | null;
  workshopName?: string;
  cost?: number | null;
  notes?: string;
  items: Array<{
    itemName: string;
    action: string;
    notes?: string;
  }>;
}

export interface CreateInspectionRequest {
  inspectedAt: string;
  odometerValue?: number | null;
  notes?: string;
  items: Array<{
    itemName: string;
    result: 'good' | 'warning' | 'bad';
    notes?: string;
  }>;
}

// ============ CONTEXT TYPES ============

export interface AuthContextType {
  user: UserWithoutPassword | null;
  isLoading: boolean;
  isAuthenticated: boolean;
  login: (email: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
  register: (name: string, email: string, password: string) => Promise<void>;
}

// ============ UTILITY TYPES ============

export type Nullable<T> = T | null;
export type Optional<T> = T | undefined;
export type Readonly<T> = { readonly [K in keyof T]: T[K] };

/**
 * Generic type for API endpoint handlers
 */
export type ApiHandler<TRequest = unknown, TResponse = unknown> = (
  request: TRequest,
) => Promise<TResponse>;

/**
 * Generic type for async operations with loading state
 */
export interface AsyncState<T> {
  data: T | null;
  isLoading: boolean;
  error: Error | null;
}
