/**
 * Environment Configuration
 * Centralized environment variable management with validation
 */

const requiredEnvVars = [
  'DATABASE_URL',
  'NEXTAUTH_SECRET',
  'NEXTAUTH_URL',
];

const optionalEnvVars = [
  'SECRET_KEY',
  'DEBUG',
  'LOG_LEVEL',
  'NODE_ENV',
];

/**
 * Validate that all required environment variables are set
 */
export function validateEnv() {
  const missing = requiredEnvVars.filter(
    (envVar) => !process.env[envVar],
  );

  if (missing.length > 0) {
    throw new Error(
      `Missing required environment variables: ${missing.join(', ')}`,
    );
  }
}

/**
 * Environment variables with defaults
 */
export const env = {
  // Database
  DATABASE_URL: process.env.DATABASE_URL || '',
  DATABASE_POOL_SIZE: parseInt(process.env.DATABASE_POOL_SIZE || '5', 10),

  // Authentication
  NEXTAUTH_SECRET: process.env.NEXTAUTH_SECRET || '',
  NEXTAUTH_URL: process.env.NEXTAUTH_URL || 'http://localhost:3000',
  SECRET_KEY: process.env.SECRET_KEY || 'dev-secret-key',

  // API
  API_BASE_URL:
    process.env.API_BASE_URL || 'http://localhost:3000/api/v1',
  NEXT_PUBLIC_API_URL:
    process.env.NEXT_PUBLIC_API_URL || 'http://localhost:3000/api/v1',

  // Environment
  NODE_ENV: (process.env.NODE_ENV as 'development' | 'production' | 'test') || 'development',
  DEBUG: process.env.DEBUG === 'true',
  LOG_LEVEL: process.env.LOG_LEVEL || 'info',

  // PWA
  NEXT_PUBLIC_PWA_ENABLED: process.env.NEXT_PUBLIC_PWA_ENABLED === 'true',

  // Feature Flags
  ENABLE_REGISTRATION: process.env.ENABLE_REGISTRATION !== 'false',
} as const;

/**
 * Validation at startup (server-side only)
 */
if (typeof window === 'undefined') {
  try {
    validateEnv();
  } catch (error) {
    console.error(error);
    process.exit(1);
  }
}

export type Env = typeof env;
