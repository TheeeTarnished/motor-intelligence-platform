/**
 * Odometer Endpoints
 * GET /api/v1/motorcycles/{id}/odometer-logs - List odometer logs
 * POST /api/v1/motorcycles/{id}/odometer-logs - Create odometer log
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { createOdometerLogSchema } from '@/backend/lib/validations';
import { formatErrorResponse, formatSuccessResponse, parsePagination, calculateOffset } from '@/backend/lib/utils/helpers';

interface RouteParams {
  params: Promise<{ id: string }>;
}

/**
 * GET /api/v1/motorcycles/{id}/odometer-logs
 * List odometer logs for a motorcycle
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

    // Parse pagination
    const { searchParams } = new URL(request.url);
    const { page, limit } = parsePagination({
      page: searchParams.get('page'),
      limit: searchParams.get('limit'),
    });

    const offset = calculateOffset(page, limit);

    // Get total count
    const total = await db.odometerLog.count({
      where: { motorcycleId },
    });

    // Get logs
    const logs = await db.odometerLog.findMany({
      where: { motorcycleId },
      skip: offset,
      take: limit,
      orderBy: { recordedAt: 'desc' },
    });

    return Response.json(
      formatSuccessResponse({
        data: logs,
        pagination: {
          page,
          limit,
          total,
          pages: Math.ceil(total / limit),
        },
      }),
      { status: 200 },
    );
  } catch (error) {
    console.error('Get odometer logs error:', error);
    return Response.json(
      formatErrorResponse('Failed to get odometer logs'),
      { status: 500 },
    );
  }
}

/**
 * POST /api/v1/motorcycles/{id}/odometer-logs
 * Create new odometer log
 */
export async function POST(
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

    const body = await request.json();

    // Validate input
    const validation = createOdometerLogSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const { odometerValue, recordedAt, note } = validation.data;

    // Check if odometer value is not less than current
    if (odometerValue < (motorcycle.currentOdometer ?? 0)) {
      return Response.json(
        formatErrorResponse('Odometer cannot decrease'),
        { status: 400 },
      );
    }

    // Create log
    const log = await db.odometerLog.create({
      data: {
        motorcycleId,
        odometerValue,
        recordedAt: new Date(recordedAt),
        note: note || null,
      },
    });

    // Update motorcycle current odometer
    await db.motorcycle.update({
      where: { id: motorcycleId },
      data: { currentOdometer: odometerValue },
    });

    return Response.json(
      formatSuccessResponse(log, 'Odometer log created successfully'),
      { status: 201 },
    );
  } catch (error) {
    console.error('Create odometer log error:', error);
    return Response.json(
      formatErrorResponse('Failed to create odometer log'),
      { status: 500 },
    );
  }
}
