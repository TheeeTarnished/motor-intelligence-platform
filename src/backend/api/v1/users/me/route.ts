/**
 * User Profile Endpoints
 * GET /api/v1/users/me - Get current user profile
 * PATCH /api/v1/users/me - Update current user profile
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { updateProfileSchema } from '@/backend/lib/validations';
import { formatErrorResponse, formatSuccessResponse } from '@/backend/lib/utils/helpers';
import { User } from '@/types';

/**
 * GET /api/v1/users/me
 * Get current authenticated user profile
 * TODO: Add authentication middleware to verify user
 */
export async function GET(request: NextRequest): Promise<Response> {
  try {
    // TODO: Get user ID from session/token
    // For now, return placeholder
    
    const userId = request.headers.get('x-user-id');
    if (!userId) {
      return Response.json(
        formatErrorResponse('Unauthorized'),
        { status: 401 },
      );
    }

    const user = await db.user.findUnique({
      where: { id: userId },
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

    if (!user) {
      return Response.json(
        formatErrorResponse('User not found'),
        { status: 404 },
      );
    }

    return Response.json(
      formatSuccessResponse(user),
      { status: 200 },
    );
  } catch (error) {
    console.error('Get profile error:', error);
    return Response.json(
      formatErrorResponse('Failed to get profile'),
      { status: 500 },
    );
  }
}

/**
 * PATCH /api/v1/users/me
 * Update current user profile
 */
export async function PATCH(request: NextRequest): Promise<Response> {
  try {
    const userId = request.headers.get('x-user-id');
    if (!userId) {
      return Response.json(
        formatErrorResponse('Unauthorized'),
        { status: 401 },
      );
    }

    const body = await request.json();

    // Validate input
    const validation = updateProfileSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const { name, email } = validation.data;

    // Check if email is already taken (if updating email)
    if (email) {
      const existingUser = await db.user.findUnique({
        where: { email },
      });

      if (existingUser && existingUser.id !== userId) {
        return Response.json(
          formatErrorResponse('Email already in use'),
          { status: 409 },
        );
      }
    }

    // Update user
    const updatedUser = await db.user.update({
      where: { id: userId },
      data: {
        ...(name && { name }),
        ...(email && { email }),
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
      formatSuccessResponse(updatedUser, 'Profile updated successfully'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Update profile error:', error);
    return Response.json(
      formatErrorResponse('Failed to update profile'),
      { status: 500 },
    );
  }
}
