import { NextRequest } from 'next/server';
import { forwardCodeChallenge, proxyError, readJsonObject } from '@/lib/auth';

export const runtime = 'nodejs';

/** Password step: the API emails a sign-in code; cookies are only set by /api/auth/verify-code. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  if (!body) return proxyError(400, 'Data login tidak valid.');
  return forwardCodeChallenge('/auth/login', body, 'Email atau kata sandi salah.');
}
