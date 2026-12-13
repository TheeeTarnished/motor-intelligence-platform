import { NextRequest } from 'next/server';
import { forwardMessage, proxyError, readJsonObject } from '@/lib/auth';

export const runtime = 'nodejs';

/** Sets the new password with the emailed code. No session is created: the user signs in again. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  if (!body) return proxyError(400, 'Data kata sandi tidak valid.');
  return forwardMessage(
    '/auth/reset-password',
    { email: body.email, code: body.code, password: body.password },
    'Kode salah atau sudah kedaluwarsa.',
    'Kata sandi baru tersimpan. Silakan masuk.',
  );
}
