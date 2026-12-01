import { NextRequest } from 'next/server';
import { cookies } from 'next/headers';
import { db } from './db';

export async function getCurrentUser(request: NextRequest) {
  const cookieStore = await cookies();
  const userId = cookieStore.get('auth_token')?.value;

  if (!userId) {
    return null;
  }

  const user = await db.user.findUnique({
    where: { id: userId },
    select: {
      id: true,
      name: true,
      email: true,
      role: true,
      isActive: true,
    },
  });

  if (!user || !user.isActive) {
    return null;
  }

  return user;
}

export async function requireAuth(request: NextRequest) {
  const user = await getCurrentUser(request);
  if (!user) {
    throw new Error('Unauthorized');
  }
  return user;
}

export function requireRole(user: any, role: string) {
  if (user.role !== role) {
    throw new Error('Forbidden');
  }
}
