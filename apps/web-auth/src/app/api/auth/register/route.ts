import { NextRequest } from 'next/server';
import { forwardCodeChallenge, proxyError, readJsonObject } from '@/lib/auth';

export const runtime = 'nodejs';

/** Creates the account; like login, the session starts only after the emailed code is entered. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  if (!body) return proxyError(400, 'Data registrasi tidak valid.');
  return forwardCodeChallenge('/auth/register', body, 'Registrasi gagal. Silakan coba lagi.');
}
