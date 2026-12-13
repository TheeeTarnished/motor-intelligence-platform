import { NextRequest } from 'next/server';
import { forwardMessage, proxyError, readJsonObject } from '@/lib/auth';

export const runtime = 'nodejs';

/** Asks the API to email a reset code. The API answers the same whether or not the email exists. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  if (!body) return proxyError(400, 'Data email tidak valid.');
  return forwardMessage(
    '/auth/forgot-password',
    { email: body.email },
    'Kode belum dapat dikirim. Silakan coba lagi.',
    'Jika email terdaftar, kode atur ulang kata sandi sudah dikirim.',
  );
}
