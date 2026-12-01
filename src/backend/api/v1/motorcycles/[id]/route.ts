/**
 * Motorcycle Detail Endpoints
 * GET /api/v1/motorcycles/{id} - Get motorcycle details
 * PATCH /api/v1/motorcycles/{id} - Update motorcycle
 * DELETE /api/v1/motorcycles/{id} - Delete motorcycle
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { updateMotorcycleSchema } from '@/backend/lib/validations';
import { formatErrorResponse, formatSuccessResponse } from '@/backend/lib/utils/helpers';

interface RouteParams {
  params: Promise<{ id: string }>;
}

/**
 * GET /api/v1/motorcycles/{id}
 * Get motorcycle details with related data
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

    const { id } = await params;

    // Get motorcycle and verify ownership
    const motorcycle = await db.motorcycle.findFirst({
      where: {
        id,
        ownerId: userId,
      },
      include: {
        odometerLogs: {
          orderBy: { recordedAt: 'desc' },
          take: 10,
        },
        maintenanceRecords: {
          orderBy: { performedAt: 'desc' },
          take: 5,
        },
        inspections: {
          orderBy: { inspectedAt: 'desc' },
          take: 5,
        },
        schedules: {
          include: {
            rule: {
              include: {
                component: true,
              },
            },
          },
        },
      },
    });

    if (!motorcycle) {
      return Response.json(
        formatErrorResponse('Motorcycle not found'),
        { status: 404 },
      );
    }

    return Response.json(
      formatSuccessResponse(motorcycle),
      { status: 200 },
    );
  } catch (error) {
    console.error('Get motorcycle error:', error);
    return Response.json(
      formatErrorResponse('Failed to get motorcycle'),
      { status: 500 },
    );
  }
}

/**
 * PATCH /api/v1/motorcycles/{id}
 * Update motorcycle details
 */
export async function PATCH(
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

    const { id } = await params;

    // Verify ownership
    const existingMoto = await db.motorcycle.findFirst({
      where: {
        id,
        ownerId: userId,
      },
    });

    if (!existingMoto) {
      return Response.json(
        formatErrorResponse('Motorcycle not found'),
        { status: 404 },
      );
    }

    const body = await request.json();

    // Validate input
    const validation = updateMotorcycleSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    // Don't allow odometer to decrease
    if (validation.data.currentOdometer && validation.data.currentOdometer < (existingMoto.currentOdometer ?? 0)) {
      return Response.json(
        formatErrorResponse('Odometer cannot decrease'),
        { status: 400 },
      );
    }

    // Update motorcycle
    const updated = await db.motorcycle.update({
      where: { id },
      data: validation.data,
    });

    return Response.json(
      formatSuccessResponse(updated, 'Motorcycle updated successfully'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Update motorcycle error:', error);
    return Response.json(
      formatErrorResponse('Failed to update motorcycle'),
      { status: 500 },
    );
  }
}

/**
 * DELETE /api/v1/motorcycles/{id}
 * Delete motorcycle and all related data (cascading delete)
 */
export async function DELETE(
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

    const { id } = await params;

    // Verify ownership
    const motorcycle = await db.motorcycle.findFirst({
      where: {
        id,
        ownerId: userId,
      },
    });

    if (!motorcycle) {
      return Response.json(
        formatErrorResponse('Motorcycle not found'),
        { status: 404 },
      );
    }

    // Delete motorcycle and all related data (Prisma handles cascading)
    await db.motorcycle.delete({
      where: { id },
    });

    return Response.json(
      formatSuccessResponse(null, 'Motorcycle deleted successfully'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Delete motorcycle error:', error);
    return Response.json(
      formatErrorResponse('Failed to delete motorcycle'),
      { status: 500 },
    );
  }
}
