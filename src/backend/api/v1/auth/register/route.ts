/**
 * Register Endpoint
 * POST /api/v1/auth/register
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { registerSchema } from '@/backend/lib/validations';
import { hashPassword, normalizeEmail, formatErrorResponse, formatSuccessResponse } from '@/backend/lib/utils/helpers';
import { User } from '@/types';

export async function POST(request: NextRequest): Promise<Response> {
  try {
    const body = await request.json();

    // Validate input
    const validation = registerSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const { name, email, password } = validation.data;
    const normalizedEmail = normalizeEmail(email);

    // Check if user already exists
    const existingUser = await db.user.findUnique({
      where: { email: normalizedEmail },
    });

    if (existingUser) {
      return Response.json(
        formatErrorResponse('Email already registered'),
        { status: 409 },
      );
    }

    // Hash password
    const hashedPassword = await hashPassword(password);

    // Create user with owner role by default
    const user = await db.user.create({
      data: {
        name,
        email: normalizedEmail,
        password: hashedPassword,
        role: 'owner',
        isActive: true,
      },
    });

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

    return Response.json(
      formatSuccessResponse(userResponse, 'Registration successful'),
      { status: 201 },
    );
  } catch (error) {
    console.error('Registration error:', error);
    return Response.json(
      formatErrorResponse('Registration failed'),
      { status: 500 },
    );
  }
}
