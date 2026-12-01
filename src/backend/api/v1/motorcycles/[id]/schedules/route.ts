/**
 * Schedule Endpoints
 * GET /api/v1/motorcycles/{id}/schedules - Get calculated schedules for a motorcycle
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { formatErrorResponse, formatSuccessResponse } from '@/backend/lib/utils/helpers';
import { MAINTENANCE_STATUS } from '@/config/constants';

interface RouteParams {
  params: Promise<{ id: string }>;
}

/**
 * Calculate schedule status based on odometer and date
 */
function calculateScheduleStatus(
  lastOdometer: number,
  currentOdometer: number,
  intervalKm: number | null,
  lastDate: Date,
  currentDate: Date,
  intervalDays: number | null,
  reminderThreshold: number,
): string {
  // Calculate if due based on odometer
  const kmDue = intervalKm ? lastOdometer + intervalKm : null;
  const kmOverdue = kmDue && currentOdometer >= kmDue;

  // Calculate if due based on date
  const daysElapsed = Math.floor((currentDate.getTime() - lastDate.getTime()) / (1000 * 60 * 60 * 24));
  const daysOverdue = intervalDays && daysElapsed >= intervalDays;

  // Determine status
  if (kmOverdue || daysOverdue) {
    return MAINTENANCE_STATUS.OVERDUE;
  }

  // Check if upcoming (within threshold)
  if (kmDue && currentOdometer >= kmDue - reminderThreshold) {
    return MAINTENANCE_STATUS.DUE;
  }

  if (intervalDays && daysElapsed >= intervalDays - reminderThreshold) {
    return MAINTENANCE_STATUS.DUE;
  }

  return MAINTENANCE_STATUS.UPCOMING;
}

/**
 * GET /api/v1/motorcycles/{id}/schedules
 * Calculate and return maintenance schedules
 */
export async function GET(
  request: NextRequest,
  { params }: RouteParams,
): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId) {
      return Response.json(
        formatErrorResponse('Unauthorized'),
        { status: 401 },
      );
    }

    const { id: motorcycleId } = await params;

    // Verify motorcycle ownership
    const motorcycle = await db.motorcycle.findFirst({
      where: {
        id: motorcycleId,
        ownerId: userId,
      },
    });

    if (!motorcycle) {
      return Response.json(
        formatErrorResponse('Motorcycle not found'),
        { status: 404 },
      );
    }

    // Get all active maintenance rules
    const rules = await db.maintenanceRule.findMany({
      where: { isActive: true },
      include: {
        component: true,
      },
    });

    // Calculate schedules
    const schedules = [];
    const now = new Date();

    for (const rule of rules) {
      if (!rule.component) continue;

      // Get last maintenance record for this component
      const lastRecord = await db.maintenanceRecord.findFirst({
        where: {
          motorcycleId,
          items: {
            some: {
              OR: [
                { itemName: rule.component.name },
                { itemName: rule.component.category },
              ],
            },
          },
        },
        orderBy: { performedAt: 'desc' },
      });

      const baseDate = lastRecord?.performedAt || motorcycle.createdAt;
      const baseOdometer = lastRecord?.odometerValue ?? motorcycle.currentOdometer ?? 0;

      // Calculate due values
      const dueOdometer = rule.intervalKm ? baseOdometer + rule.intervalKm : null;
      const dueDate = rule.intervalDays
        ? new Date(baseDate.getTime() + rule.intervalDays * 24 * 60 * 60 * 1000)
        : null;

      // Calculate status
      const status = calculateScheduleStatus(
        baseOdometer,
        motorcycle.currentOdometer ?? 0,
        rule.intervalKm,
        baseDate,
        now,
        rule.intervalDays,
        rule.reminderThreshold ?? 0,
      );

      schedules.push({
        id: `${motorcycleId}-${rule.id}`,
        motorcycleId,
        ruleId: rule.id,
        component: rule.component,
        rule,
        lastRecordDate: lastRecord?.performedAt || null,
        lastOdometer: baseOdometer,
        dueOdometer,
        dueDate,
        currentOdometer: motorcycle.currentOdometer,
        status,
        daysRemaining: dueDate
          ? Math.max(
              0,
              Math.floor((dueDate.getTime() - now.getTime()) / (1000 * 60 * 60 * 24)),
            )
          : null,
        kmRemaining: dueOdometer
          ? Math.max(0, dueOdometer - (motorcycle.currentOdometer ?? 0))
          : null,
      });
    }

    // Sort by status (overdue, due, upcoming)
    const statusOrder = {
      [MAINTENANCE_STATUS.OVERDUE]: 0,
      [MAINTENANCE_STATUS.DUE]: 1,
      [MAINTENANCE_STATUS.UPCOMING]: 2,
    };

    schedules.sort((a, b) => statusOrder[a.status as keyof typeof statusOrder] - statusOrder[b.status as keyof typeof statusOrder]);

    return Response.json(
      formatSuccessResponse({
        motorcycleId,
        currentOdometer: motorcycle.currentOdometer,
        lastOdometerUpdate: motorcycle.updatedAt,
        schedules,
        summary: {
          total: schedules.length,
          overdue: schedules.filter((s) => s.status === MAINTENANCE_STATUS.OVERDUE).length,
          due: schedules.filter((s) => s.status === MAINTENANCE_STATUS.DUE).length,
          upcoming: schedules.filter((s) => s.status === MAINTENANCE_STATUS.UPCOMING).length,
        },
      }),
      { status: 200 },
    );
  } catch (error) {
    console.error('Get schedules error:', error);
    return Response.json(
      formatErrorResponse('Failed to get schedules'),
      { status: 500 },
    );
  }
}
