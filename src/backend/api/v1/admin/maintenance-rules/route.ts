/**
 * Admin Maintenance Rules Endpoints
 * GET /api/v1/admin/maintenance-rules - List rules
 * POST /api/v1/admin/maintenance-rules - Create rule
 * PATCH /api/v1/admin/maintenance-rules/{id} - Update rule
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { createMaintenanceRuleSchema, updateMaintenanceRuleSchema } from '@/backend/lib/validations';
import { formatErrorResponse, formatSuccessResponse, parsePagination, calculateOffset } from '@/backend/lib/utils/helpers';

/**
 * Verify admin role
 */
async function verifyAdmin(userId: string): Promise<boolean> {
  const user = await db.user.findUnique({
    where: { id: userId },
    select: { role: true },
  });
  return user?.role === 'admin';
}

/**
 * GET /api/v1/admin/maintenance-rules
 */
export async function GET(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId || !(await verifyAdmin(userId))) {
      return Response.json(formatErrorResponse('Unauthorized'), { status: 403 });
    }

    const { searchParams } = new URL(request.url);
    const { page, limit } = parsePagination({
      page: searchParams.get('page'),
      limit: searchParams.get('limit'),
    });

    const offset = calculateOffset(page, limit);
    const total = await db.maintenanceRule.count();

    const rules = await db.maintenanceRule.findMany({
      include: {
        component: true,
      },
      skip: offset,
      take: limit,
      orderBy: { createdAt: 'desc' },
    });

    return Response.json(
      formatSuccessResponse({
        data: rules,
        pagination: { page, limit, total, pages: Math.ceil(total / limit) },
      }),
      { status: 200 },
    );
  } catch (error) {
    console.error('Get rules error:', error);
    return Response.json(formatErrorResponse('Failed to get rules'), { status: 500 });
  }
}

/**
 * POST /api/v1/admin/maintenance-rules
 */
export async function POST(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId || !(await verifyAdmin(userId))) {
      return Response.json(formatErrorResponse('Unauthorized'), { status: 403 });
    }

    const body = await request.json();
    const validation = createMaintenanceRuleSchema.safeParse(body);

    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    // Verify component exists
    const component = await db.component.findUnique({
      where: { id: validation.data.componentId },
    });

    if (!component) {
      return Response.json(formatErrorResponse('Component not found'), { status: 404 });
    }

    const rule = await db.maintenanceRule.create({
      data: validation.data,
      include: {
        component: true,
      },
    });

    return Response.json(
      formatSuccessResponse(rule, 'Rule created successfully'),
      { status: 201 },
    );
  } catch (error) {
    console.error('Create rule error:', error);
    return Response.json(formatErrorResponse('Failed to create rule'), { status: 500 });
  }
}

/**
 * PATCH /api/v1/admin/maintenance-rules/{id}
 */
export async function PATCH(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId || !(await verifyAdmin(userId))) {
      return Response.json(formatErrorResponse('Unauthorized'), { status: 403 });
    }

    const body = await request.json();
    const { id, ...updates } = body as { id?: string; componentId?: string; intervalKm?: number | null; intervalDays?: number | null; reminderThreshold?: number; sourceNote?: string; isActive?: boolean };
    if (!id) {
      return Response.json(formatErrorResponse('Rule id is required'), { status: 400 });
    }
    const validation = updateMaintenanceRuleSchema.safeParse(updates);

    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const rule = await db.maintenanceRule.update({
      where: { id },
      data: validation.data,
      include: {
        component: true,
      },
    });

    return Response.json(
      formatSuccessResponse(rule, 'Rule updated successfully'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Update rule error:', error);
    return Response.json(formatErrorResponse('Failed to update rule'), { status: 500 });
  }
}
