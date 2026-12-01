/**
 * Dashboard Endpoint
 * GET /api/v1/dashboard - Get dashboard summary for current user
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { formatErrorResponse, formatSuccessResponse } from '@/backend/lib/utils/helpers';
import { MAINTENANCE_STATUS } from '@/config/constants';

/**
 * GET /api/v1/dashboard
 * Get dashboard summary with motorcycles, recent records, and upcoming schedules
 */
export async function GET(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId) {
      return Response.json(
        formatErrorResponse('Unauthorized'),
        { status: 401 },
      );
    }

    // Get user role
    const user = await db.user.findUnique({
      where: { id: userId },
      select: { role: true },
    });

    if (!user) {
      return Response.json(
        formatErrorResponse('User not found'),
        { status: 404 },
      );
    }

    // If admin, return admin dashboard
    if (user.role === 'admin') {
      const [totalUsers, totalMotorcycles, totalRecords, totalComponents, totalRules] = await Promise.all([
        db.user.count(),
        db.motorcycle.count(),
        db.maintenanceRecord.count(),
        db.component.count(),
        db.maintenanceRule.count(),
      ]);

      const activeRules = await db.maintenanceRule.count({
        where: { isActive: true },
      });

      return Response.json(
        formatSuccessResponse({
          userType: 'admin',
          totalUsers,
          totalMotorcycles,
          totalMaintenanceRecords: totalRecords,
          totalComponents,
          totalRules,
          activeRules,
        }),
        { status: 200 },
      );
    }

    // Owner dashboard
    const motorcycles = await db.motorcycle.findMany({
      where: { ownerId: userId },
      select: {
        id: true,
        brand: true,
        model: true,
        currentOdometer: true,
      },
    });

    const recentRecords = await db.maintenanceRecord.findMany({
      where: {
        motorcycle: { ownerId: userId },
      },
      include: {
        motorcycle: {
          select: {
            brand: true,
            model: true,
          },
        },
        items: true,
      },
      orderBy: { performedAt: 'desc' },
      take: 5,
    });

    // Calculate overdue/upcoming schedules
    let schedulesSummary = {
      overdue: 0,
      due: 0,
      upcoming: 0,
    };

    const now = new Date();

    for (const moto of motorcycles) {
      const rules = await db.maintenanceRule.findMany({
        where: { isActive: true },
      });

      for (const rule of rules) {
        const lastRecord = await db.maintenanceRecord.findFirst({
          where: {
            motorcycleId: moto.id,
          },
          orderBy: { performedAt: 'desc' },
        });

        const baseDate = lastRecord?.performedAt || new Date();
        const baseOdometer = lastRecord?.odometerValue || 0;

        // Check odometer
        if (rule.intervalKm) {
          const kmDue = baseOdometer + rule.intervalKm;
          if ((moto.currentOdometer ?? 0) >= kmDue) {
            schedulesSummary.overdue++;
            continue;
          }
          if ((moto.currentOdometer ?? 0) >= kmDue - (rule.reminderThreshold ?? 0)) {
            schedulesSummary.due++;
            continue;
          }
        }

        // Check date
        if (rule.intervalDays) {
          const daysElapsed = Math.floor((now.getTime() - baseDate.getTime()) / (1000 * 60 * 60 * 24));
          if (daysElapsed >= rule.intervalDays) {
            schedulesSummary.overdue++;
            continue;
          }
          if (daysElapsed >= rule.intervalDays - (rule.reminderThreshold ?? 0)) {
            schedulesSummary.due++;
            continue;
          }
        }

        schedulesSummary.upcoming++;
      }
    }

    return Response.json(
      formatSuccessResponse({
        userType: 'owner',
        motorcycles: {
          total: motorcycles.length,
          list: motorcycles,
        },
        recentMaintenanceRecords: recentRecords,
        schedulesSummary,
      }),
      { status: 200 },
    );
  } catch (error) {
    console.error('Dashboard error:', error);
    return Response.json(
      formatErrorResponse('Failed to get dashboard'),
      { status: 500 },
    );
  }
}
