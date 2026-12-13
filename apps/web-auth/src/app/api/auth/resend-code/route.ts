import { NextRequest } from 'next/server';
import { forwardCodeChallenge, proxyError, readJsonObject } from '@/lib/auth';

export const runtime = 'nodejs';

/** Sends a new sign-in code for an existing challenge; answers with the new challenge id. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  if (!body) return proxyError(400, 'Data kode tidak valid.');
  return forwardCodeChallenge('/auth/resend-code', { challengeId: body.challengeId }, 'Kode belum dapat dikirim ulang.');
}
