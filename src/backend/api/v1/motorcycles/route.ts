/**
 * Motorcycles Endpoints
 * GET /api/v1/motorcycles - List user's motorcycles
 * POST /api/v1/motorcycles - Create new motorcycle
 */

import { NextRequest } from 'next/server';
import { db } from '@/backend/lib/db';
import { createMotorcycleSchema } from '@/backend/lib/validations';
import { formatErrorResponse, formatSuccessResponse, parsePagination, calculateOffset } from '@/backend/lib/utils/helpers';

/**
 * GET /api/v1/motorcycles
 * List all motorcycles for current user with pagination
 */
export async function GET(request: NextRequest): Promise<Response> {
  try {
    // TODO: Get user ID from session/token
    const userId = request.headers.get('x-user-id');
    if (!userId) {
      return Response.json(
        formatErrorResponse('Unauthorized'),
        { status: 401 },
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
    const total = await db.motorcycle.count({
      where: { ownerId: userId },
    });

    // Get motorcycles
    const motorcycles = await db.motorcycle.findMany({
      where: { ownerId: userId },
      skip: offset,
      take: limit,
      orderBy: { createdAt: 'desc' },
    });

    return Response.json(
      formatSuccessResponse({
        data: motorcycles,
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
    console.error('Get motorcycles error:', error);
    return Response.json(
      formatErrorResponse('Failed to get motorcycles'),
      { status: 500 },
    );
  }
}

/**
 * POST /api/v1/motorcycles
 * Create new motorcycle for current user
 */
export async function POST(request: NextRequest): Promise<Response> {
  try {
    // TODO: Get user ID from session/token
    const userId = request.headers.get('x-user-id');
    if (!userId) {
      return Response.json(
        formatErrorResponse('Unauthorized'),
        { status: 401 },
      );
    }

    const body = await request.json();

    // Validate input
    const validation = createMotorcycleSchema.safeParse(body);
    if (!validation.success) {
      return Response.json(
        formatErrorResponse('Validation failed', validation.error.errors[0].message),
        { status: 400 },
      );
    }

    const { brand, model, productionYear, licensePlate, currentOdometer } = validation.data;

    // Create motorcycle
    const motorcycle = await db.motorcycle.create({
      data: {
        ownerId: userId,
        brand,
        model,
        productionYear,
        licensePlate: licensePlate || null,
        currentOdometer: currentOdometer || 0,
      },
    });

    return Response.json(
      formatSuccessResponse(motorcycle, 'Motorcycle created successfully'),
      { status: 201 },
    );
  } catch (error) {
    console.error('Create motorcycle error:', error);
    return Response.json(
      formatErrorResponse('Failed to create motorcycle'),
      { status: 500 },
    );
  }
}
