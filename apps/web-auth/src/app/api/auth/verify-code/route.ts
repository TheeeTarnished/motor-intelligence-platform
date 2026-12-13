import { NextRequest } from 'next/server';
import { forwardSession, proxyError, readJsonObject } from '@/lib/auth';

export const runtime = 'nodejs';

/** Exchanges the emailed code for a session kept in HttpOnly cookies; tokens never reach the browser JSON. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  if (!body) return proxyError(400, 'Data kode tidak valid.');
  return forwardSession('/auth/verify-code', { challengeId: body.challengeId, code: body.code }, 'Kode salah atau sudah kedaluwarsa.');
}
