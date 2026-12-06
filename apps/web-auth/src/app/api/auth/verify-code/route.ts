import { NextRequest, NextResponse } from 'next/server';
import {
  API_BASE_URL,
  authEnvelopeData,
  backendError,
  getTokenPayload,
  proxyError,
  readJson,
  readJsonObject,
  setAuthCookies,
} from '@/lib/auth';

export const runtime = 'nodejs';

/** Exchanges the emailed code for a session kept in HttpOnly cookies; tokens never reach the browser JSON. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  if (!body) return proxyError(400, 'Data kode tidak valid.');

  try {
    const upstream = await fetch(`${API_BASE_URL}/auth/verify-code`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ challengeId: body.challengeId, code: body.code }),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (!upstream.ok) {
      return proxyError(upstream.status, backendError(responseBody, 'Kode salah atau sudah kedaluwarsa.'));
    }
    const tokenPayload = getTokenPayload(authEnvelopeData(responseBody));
    if (!tokenPayload || typeof tokenPayload.accessToken !== 'string' || typeof tokenPayload.refreshToken !== 'string') {
      return proxyError(502, 'Kode diterima, tetapi respons token backend belum sesuai kontrak.');
    }
    const response = NextResponse.json({ message: 'Login berhasil.' });
    setAuthCookies(response, tokenPayload);
    return response;
  } catch {
    return proxyError(502, 'Layanan belum dapat dihubungi. Coba lagi nanti.');
  }
}
