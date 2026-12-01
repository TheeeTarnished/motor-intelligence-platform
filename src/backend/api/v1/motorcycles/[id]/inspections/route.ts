/**
 * Inspection Endpoints
 * GET /api/v1/motorcycles/{id}/inspections - List inspections
 * POST /api/v1/motorcycles/{id}/inspections - Create inspection
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { createInspectionSchema } from '@/backend/lib/validations';
import { formatErrorResponse, formatSuccessResponse, parsePagination, calculateOffset } from '@/backend/lib/utils/helpers';

interface RouteParams {
  params: Promise<{ id: string }>;
}

/**
 * GET /api/v1/motorcycles/{id}/inspections
 * List inspections for a motorcycle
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
    const total = await db.inspection.count({
      where: { motorcycleId },
    });

    // Get inspections with items
    const inspections = await db.inspection.findMany({
      where: { motorcycleId },
      include: {
        items: true,
      },
      skip: offset,
      take: limit,
      orderBy: { inspectedAt: 'desc' },
    });

    return Response.json(
      formatSuccessResponse({
        data: inspections,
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
    console.error('Get inspections error:', error);
    return Response.json(
      formatErrorResponse('Failed to get inspections'),
      { status: 500 },
    );
  }
}

/**
 * POST /api/v1/motorcycles/{id}/inspections
 * Create new inspection with items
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
    const validation = createInspectionSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const { inspectedAt, odometerValue, notes, items } = validation.data;

    // Create inspection with items
    const inspection = await db.inspection.create({
      data: {
        motorcycleId,
        inspectedAt: new Date(inspectedAt),
        odometerValue: odometerValue || null,
        notes: notes || null,
        items: {
          create: items.map((item) => ({
            itemName: item.itemName,
            result: item.result,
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
      formatSuccessResponse(inspection, 'Inspection created successfully'),
      { status: 201 },
    );
  } catch (error) {
    console.error('Create inspection error:', error);
    return Response.json(
      formatErrorResponse('Failed to create inspection'),
      { status: 500 },
    );
  }
}
