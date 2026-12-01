/**
 * Health Check Endpoint
 * GET /api/v1/health
 * Verifies if the application is running and database is accessible
 */

import { db } from '@/backend/lib/db';
import { formatSuccessResponse, formatErrorResponse } from '@/backend/lib/utils/helpers';

interface HealthCheckResponse {
  status: 'healthy' | 'unhealthy';
  timestamp: string;
  uptime: number;
  database: {
    connected: boolean;
    latency?: number;
  };
  version: string;
  environment: string;
}

export async function GET(): Promise<Response> {
  try {
    const startTime = Date.now();

    // Check database connection
    let dbConnected = false;
    let dbLatency = 0;

    try {
      const dbStartTime = Date.now();
      await db.$queryRaw`SELECT 1`;
      dbLatency = Date.now() - dbStartTime;
      dbConnected = true;
    } catch (error) {
      console.error('Database connection failed:', error);
      dbConnected = false;
    }

    const uptime = Math.floor(process.uptime());

    const healthData: HealthCheckResponse = {
      status: dbConnected ? 'healthy' : 'unhealthy',
      timestamp: new Date().toISOString(),
      uptime,
      database: {
        connected: dbConnected,
        ...(dbConnected && { latency: dbLatency }),
      },
      version: '2.0.0',
      environment: process.env.NODE_ENV || 'development',
    };

    return Response.json(formatSuccessResponse(healthData, 'Health check'), {
      status: dbConnected ? 200 : 503,
    });
  } catch (error) {
    console.error('Health check error:', error);

    return Response.json(
      formatErrorResponse('Health check failed', error instanceof Error ? error.message : 'Unknown error'),
      {
        status: 500,
      },
    );
  }
}
