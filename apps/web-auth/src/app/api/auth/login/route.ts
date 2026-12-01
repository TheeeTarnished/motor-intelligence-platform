import { NextRequest, NextResponse } from 'next/server';
import {
  API_BASE_URL,
  authEnvelopeData,
  backendError,
  getTokenPayload,
  proxyError,
  readJson,
  setAuthCookies,
} from '@/lib/auth';

export const runtime = 'nodejs';

export async function POST(request: NextRequest) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return proxyError(400, 'Data login tidak valid.');
  }

  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    return proxyError(400, 'Data login tidak valid.');
  }

  try {
    const upstream = await fetch(`${API_BASE_URL}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(body),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (!upstream.ok) {
      return proxyError(upstream.status, backendError(responseBody, 'Email atau kata sandi salah.'));
    }

    const tokenPayload = getTokenPayload(authEnvelopeData(responseBody));
    if (!tokenPayload || typeof tokenPayload.accessToken !== 'string' || typeof tokenPayload.refreshToken !== 'string') {
      // No guessed token key / session format: surface a clear contract mismatch.
      return proxyError(502, 'Login berhasil, tetapi respons token backend belum sesuai kontrak.');
    }

    const response = NextResponse.json({ message: 'Login berhasil.' });
    setAuthCookies(response, tokenPayload);
    return response;
  } catch {
    return proxyError(502, 'Layanan belum dapat dihubungi. Coba lagi nanti.');
  }
}
