import { NextRequest, NextResponse } from 'next/server';
import {
  API_BASE_URL,
  authEnvelopeData,
  clearAuthCookies,
  getTokenPayload,
  proxyError,
  readJson,
  setAuthCookies,
} from '@/lib/auth';

export const runtime = 'nodejs';

export async function POST(request: NextRequest) {
  const refreshToken = request.cookies.get('mip_refresh_token')?.value;
  if (!refreshToken) {
    const response = proxyError(401, 'Sesi sudah berakhir. Silakan masuk kembali.');
    clearAuthCookies(response);
    return response;
  }

  try {
    const upstream = await fetch(`${API_BASE_URL}/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ refreshToken }),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (!upstream.ok) {
      const response = proxyError(upstream.status, 'Sesi sudah berakhir. Silakan masuk kembali.');
      clearAuthCookies(response);
      return response;
    }

    const tokenPayload = getTokenPayload(authEnvelopeData(responseBody));
    if (!tokenPayload || typeof tokenPayload.accessToken !== 'string' || typeof tokenPayload.refreshToken !== 'string') {
      const response = proxyError(502, 'Respons sesi backend belum sesuai kontrak.');
      clearAuthCookies(response);
      return response;
    }

    const response = NextResponse.json({ message: 'Sesi diperbarui.' });
    setAuthCookies(response, tokenPayload);
    return response;
  } catch {
    return proxyError(502, 'Layanan belum dapat dihubungi. Coba lagi nanti.');
  }
}
