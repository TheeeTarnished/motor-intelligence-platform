/**
 * Maintenance Endpoints
 * GET /api/v1/motorcycles/{id}/maintenance-records - List maintenance records
 * POST /api/v1/motorcycles/{id}/maintenance-records - Create maintenance record
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { createMaintenanceRecordSchema } from '@/backend/lib/validations';
import { formatErrorResponse, formatSuccessResponse, parsePagination, calculateOffset } from '@/backend/lib/utils/helpers';

interface RouteParams {
  params: Promise<{ id: string }>;
}

/**
 * GET /api/v1/motorcycles/{id}/maintenance-records
 * List maintenance records for a motorcycle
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
    const total = await db.maintenanceRecord.count({
      where: { motorcycleId },
    });

    // Get records with items
    const records = await db.maintenanceRecord.findMany({
      where: { motorcycleId },
      include: {
        items: true,
      },
      skip: offset,
      take: limit,
      orderBy: { performedAt: 'desc' },
    });

    return Response.json(
      formatSuccessResponse({
        data: records,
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
    console.error('Get maintenance records error:', error);
    return Response.json(
      formatErrorResponse('Failed to get maintenance records'),
      { status: 500 },
    );
  }
}

/**
 * POST /api/v1/motorcycles/{id}/maintenance-records
 * Create new maintenance record with items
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
    const validation = createMaintenanceRecordSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const { performedAt, odometerValue, workshopName, cost, notes, items } = validation.data;

    // Create record with items
    const record = await db.maintenanceRecord.create({
      data: {
        motorcycleId,
        performedAt: new Date(performedAt),
        odometerValue: odometerValue || null,
        workshopName: workshopName || null,
        cost: cost || null,
        notes: notes || null,
        items: {
          create: items.map((item) => ({
            itemName: item.itemName,
            action: item.action,
            notes: item.notes || null,
          })),
        },
      },
      include: {
        items: true,
      },
    });

    // Update motorcycle odometer if provided
    if (odometerValue && odometerValue > (motorcycle.currentOdometer ?? 0)) {
      await db.motorcycle.update({
        where: { id: motorcycleId },
        data: { currentOdometer: odometerValue },
      });
    }

    return Response.json(
      formatSuccessResponse(record, 'Maintenance record created successfully'),
      { status: 201 },
    );
  } catch (error) {
    console.error('Create maintenance record error:', error);
    return Response.json(
      formatErrorResponse('Failed to create maintenance record'),
      { status: 500 },
    );
  }
}
