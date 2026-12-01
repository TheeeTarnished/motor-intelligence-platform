/**
 * Login Endpoint
 * POST /api/v1/auth/login
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { loginSchema } from '@/backend/lib/validations';
import { comparePassword, normalizeEmail, formatErrorResponse, formatSuccessResponse } from '@/backend/lib/utils/helpers';
import { User } from '@/types';

export async function POST(request: NextRequest): Promise<Response> {
  try {
    const body = await request.json();

    // Validate input
    const validation = loginSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const { email, password } = validation.data;
    const normalizedEmail = normalizeEmail(email);

    // Find user
    const user = await db.user.findUnique({
      where: { email: normalizedEmail },
    });

    if (!user) {
      return Response.json(
        formatErrorResponse('Invalid email or password'),
        { status: 401 },
      );
    }

    // Check if user is active
    if (!user.isActive) {
      return Response.json(
        formatErrorResponse('Account is disabled'),
        { status: 403 },
      );
    }

    // Verify password
    const passwordMatch = await comparePassword(password, user.password);
    if (!passwordMatch) {
      return Response.json(
        formatErrorResponse('Invalid email or password'),
        { status: 401 },
      );
    }

    // Remove password from response
    const userResponse: Partial<User> = {
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role as 'owner' | 'admin',
      isActive: user.isActive,
      createdAt: user.createdAt,
      updatedAt: user.updatedAt,
    };

    // TODO: Set session/token here (implement with next-auth or similar)
    
    return Response.json(
      formatSuccessResponse(userResponse, 'Login successful'),
      { status: 200 },
    );
  } catch (error) {
    console.error('Login error:', error);
    return Response.json(
      formatErrorResponse('Login failed'),
      { status: 500 },
    );
  }
}
