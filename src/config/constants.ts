/**
 * Application Constants
 * Centralized constants for the entire application
 */

export const APP_NAME = 'Motor Intelligence Platform';
export const APP_VERSION = '2.0.0';
export const APP_DESCRIPTION = 'Sistem Informasi Perawatan Sepeda Motor';

// Routes
export const ROUTES = {
  HOME: '/',
  LOGIN: '/login',
  REGISTER: '/register',
  DASHBOARD: '/dashboard',
  GARAGE: '/garage',
  GARAGE_ADD: '/garage/add',
  GARAGE_DETAIL: (id: string) => `/garage/${id}`,
  GARAGE_EDIT: (id: string) => `/garage/${id}/edit`,
  GARAGE_ODOMETER: (id: string) => `/garage/${id}/odometer`,
  GARAGE_MAINTENANCE: (id: string) => `/garage/${id}/maintenance`,
  GARAGE_INSPECTION: (id: string) => `/garage/${id}/inspection`,
  GARAGE_SCHEDULE: (id: string) => `/garage/${id}/schedule`,
  ADMIN_DASHBOARD: '/admin/dashboard',
  ADMIN_USERS: '/admin/users',
  ADMIN_COMPONENTS: '/admin/components',
  ADMIN_RULES: '/admin/maintenance-rules',
};

// API Endpoints
export const API_ROUTES = {
  AUTH_LOGIN: '/api/v1/auth/login',
  AUTH_REGISTER: '/api/v1/auth/register',
  AUTH_LOGOUT: '/api/v1/auth/logout',
  USERS_ME: '/api/v1/users/me',
  MOTORCYCLES: '/api/v1/motorcycles',
  MOTORCYCLE: (id: string) => `/api/v1/motorcycles/${id}`,
  ODOMETER_LOGS: (id: string) => `/api/v1/motorcycles/${id}/odometer-logs`,
  MAINTENANCE_RECORDS: (id: string) =>
    `/api/v1/motorcycles/${id}/maintenance-records`,
  INSPECTIONS: (id: string) => `/api/v1/motorcycles/${id}/inspections`,
  SCHEDULES: (id: string) => `/api/v1/motorcycles/${id}/schedules`,
  DASHBOARD: '/api/v1/dashboard',
  ADMIN_COMPONENTS: '/api/v1/admin/components',
  ADMIN_RULES: '/api/v1/admin/maintenance-rules',
  ADMIN_USERS: '/api/v1/admin/users',
  ADMIN_USER: (id: string) => `/api/v1/admin/users/${id}`,
};

// User Roles
export const USER_ROLES = {
  OWNER: 'owner',
  ADMIN: 'admin',
} as const;

// Maintenance Status
export const MAINTENANCE_STATUS = {
  UPCOMING: 'upcoming', // Belum jatuh tempo
  DUE: 'due', // Jatuh tempo
  OVERDUE: 'overdue', // Terlambat
  COMPLETED: 'completed', // Selesai
} as const;

// Pagination
export const PAGINATION = {
  DEFAULT_PAGE: 1,
  DEFAULT_LIMIT: 20,
  MAX_LIMIT: 100,
} as const;

// Validation
export const VALIDATION = {
  PASSWORD_MIN_LENGTH: 8,
  PASSWORD_MAX_LENGTH: 128,
  NAME_MIN_LENGTH: 2,
  NAME_MAX_LENGTH: 100,
  EMAIL_MAX_LENGTH: 255,
  MOTORCYCLE_MODEL_MAX_LENGTH: 100,
  NOTE_MAX_LENGTH: 1000,
} as const;

// Cache durations (in seconds)
export const CACHE_DURATION = {
  SHORT: 5 * 60, // 5 minutes
  MEDIUM: 15 * 60, // 15 minutes
  LONG: 60 * 60, // 1 hour
  VERY_LONG: 24 * 60 * 60, // 1 day
} as const;

// Time intervals
export const TIME_INTERVALS = {
  DAYS_WEEK: 7,
  DAYS_MONTH: 30,
  DAYS_YEAR: 365,
} as const;

// Error messages
export const ERROR_MESSAGES = {
  UNAUTHORIZED: 'Unauthorized access',
  FORBIDDEN: 'Forbidden access',
  NOT_FOUND: 'Resource not found',
  INVALID_INPUT: 'Invalid input provided',
  DATABASE_ERROR: 'Database error occurred',
  INTERNAL_ERROR: 'Internal server error',
  CONFLICT: 'Resource already exists',
} as const;

// Success messages
export const SUCCESS_MESSAGES = {
  CREATED: 'Resource created successfully',
  UPDATED: 'Resource updated successfully',
  DELETED: 'Resource deleted successfully',
  LOGIN_SUCCESS: 'Login successful',
  LOGOUT_SUCCESS: 'Logout successful',
} as const;
