/**
 * Admin Users Endpoints
 * GET /api/v1/admin/users - List users
 * PATCH /api/v1/admin/users/{id} - Update user
 * DELETE /api/v1/admin/users/{id} - Delete user
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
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
 * GET /api/v1/admin/users
 * List all users with pagination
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
    const total = await db.user.count();

    const users = await db.user.findMany({
      select: {
        id: true,
        name: true,
        email: true,
        role: true,
        isActive: true,
        createdAt: true,
        updatedAt: true,
      },
      skip: offset,
      take: limit,
      orderBy: { createdAt: 'desc' },
    });

    return Response.json(
      formatSuccessResponse({
        data: users,
        pagination: { page, limit, total, pages: Math.ceil(total / limit) },
      }),
      { status: 200 },
    );
  } catch (error) {
    console.error('Get users error:', error);
    return Response.json(formatErrorResponse('Failed to get users'), { status: 500 });
  }
}

/**
 * PATCH /api/v1/admin/users/{id}
 * Update user (role, isActive status)
 */
export async function PATCH(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId || !(await verifyAdmin(userId))) {
      return Response.json(formatErrorResponse('Unauthorized'), { status: 403 });
    }

    const body = await request.json();
    const { id, role, isActive } = body as { id?: string; role?: string; isActive?: boolean };
    if (!id) {
      return Response.json(formatErrorResponse('User id is required'), { status: 400 });
    }

    // Prevent self-modification of critical fields
    if (id === userId) {
      return Response.json(
        formatErrorResponse('Cannot modify your own account'),
        { status: 400 },
      );
    }

    // Validate role if provided
    if (role && !['owner', 'admin'].includes(role)) {
      return Response.json(
        formatErrorResponse('Invalid role'),
        { status: 400 },
      );
    }

    // Validate isActive is boolean if provided
    if (isActive !== undefined && typeof isActive !== 'boolean') {
      return Response.json(
        formatErrorResponse('isActive must be boolean'),
        { status: 400 },
      );
    }

    const user = await db.user.update({
      where: { id },
      data: {
        ...(role && { role }),
        ...(isActive !== undefined && { isActive }),
      },
      select: {
        id: true,
        name: true,
        email: true,
        role: true,
        isActive: true,
        createdAt: true,
        updatedAt: true,
      },
    });

    return Response.json(
      formatSuccessResponse(user, 'User updated successfully'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Update user error:', error);
    return Response.json(formatErrorResponse('Failed to update user'), { status: 500 });
  }
}

/**
 * DELETE /api/v1/admin/users/{id}
 * Delete user and all related data
 */
export async function DELETE(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId || !(await verifyAdmin(userId))) {
      return Response.json(formatErrorResponse('Unauthorized'), { status: 403 });
    }

    const { id } = await request.json() as { id?: string };
    if (!id) {
      return Response.json(formatErrorResponse('User id is required'), { status: 400 });
    }

    // Prevent self-deletion
    if (id === userId) {
      return Response.json(
        formatErrorResponse('Cannot delete your own account'),
        { status: 400 },
      );
    }

    // Delete user (cascading deletes handle related data)
    await db.user.delete({
      where: { id },
    });

    return Response.json(
      formatSuccessResponse(null, 'User deleted successfully'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Delete user error:', error);
    return Response.json(formatErrorResponse('Failed to delete user'), { status: 500 });
  }
}
