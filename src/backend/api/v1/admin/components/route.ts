/**
 * Admin Components Endpoints
 * GET /api/v1/admin/components - List components
 * POST /api/v1/admin/components - Create component
 * PATCH /api/v1/admin/components/{id} - Update component
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { createComponentSchema, updateComponentSchema } from '@/backend/lib/validations';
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
 * GET /api/v1/admin/components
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
    const total = await db.component.count();

    const components = await db.component.findMany({
      skip: offset,
      take: limit,
      orderBy: { name: 'asc' },
    });

    return Response.json(
      formatSuccessResponse({
        data: components,
        pagination: { page, limit, total, pages: Math.ceil(total / limit) },
      }),
      { status: 200 },
    );
  } catch (error) {
    console.error('Get components error:', error);
    return Response.json(formatErrorResponse('Failed to get components'), { status: 500 });
  }
}

/**
 * POST /api/v1/admin/components
 */
export async function POST(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId || !(await verifyAdmin(userId))) {
      return Response.json(formatErrorResponse('Unauthorized'), { status: 403 });
    }

    const body = await request.json();
    const validation = createComponentSchema.safeParse(body);

    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const component = await db.component.create({
      data: validation.data,
    });

    return Response.json(
      formatSuccessResponse(component, 'Component created successfully'),
      { status: 201 },
    );
  } catch (error) {
    console.error('Create component error:', error);
    return Response.json(formatErrorResponse('Failed to create component'), { status: 500 });
  }
}

/**
 * PATCH /api/v1/admin/components/{id}
 */
export async function PATCH(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId || !(await verifyAdmin(userId))) {
      return Response.json(formatErrorResponse('Unauthorized'), { status: 403 });
    }

    const body = await request.json();
    const { id, ...updates } = body as { id?: string; name?: string; category?: string; description?: string | null; isActive?: boolean };
    if (!id) {
      return Response.json(formatErrorResponse('Component id is required'), { status: 400 });
    }
    const validation = updateComponentSchema.safeParse(updates);

    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const component = await db.component.update({
      where: { id },
      data: validation.data,
    });

    return Response.json(
      formatSuccessResponse(component, 'Component updated successfully'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Update component error:', error);
    return Response.json(formatErrorResponse('Failed to update component'), { status: 500 });
  }
}
