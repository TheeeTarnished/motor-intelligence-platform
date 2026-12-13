import { NextRequest, NextResponse } from 'next/server';
import {
  API_BASE_URL,
  authEnvelopeData,
  backendError,
  clearAuthCookies,
  getTokenPayload,
  proxyError,
  readJson,
  readJsonObject,
} from '@/lib/auth';

export const runtime = 'nodejs';

const SESSION_ENDED = 'Sesi sudah berakhir. Silakan masuk kembali.';

/** The access cookie lives 15 minutes; when it is gone, the refresh cookie gets a fresh one. */
async function accessToken(request: NextRequest): Promise<string | null> {
  const current = request.cookies.get('mip_access_token')?.value;
  if (current) return current;
  const refreshToken = request.cookies.get('mip_refresh_token')?.value;
  if (!refreshToken) return null;
  const upstream = await fetch(`${API_BASE_URL}/auth/refresh`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ refreshToken }),
    cache: 'no-store',
  });
  if (!upstream.ok) return null;
  const payload = getTokenPayload(authEnvelopeData(await readJson(upstream)));
  return typeof payload?.accessToken === 'string' ? payload.accessToken : null;
}

/** Deletes the signed-in account (password asked again by the API) and clears the session cookies. */
export async function POST(request: NextRequest) {
  const body = await readJsonObject(request);
  const password = typeof body?.password === 'string' ? body.password : '';
  if (!password) return proxyError(400, 'Masukkan kata sandi Anda.');

  try {
    const token = await accessToken(request);
    if (!token) {
      const response = proxyError(401, SESSION_ENDED);
      clearAuthCookies(response);
      return response;
    }
    const upstream = await fetch(`${API_BASE_URL}/users/me`, {
      method: 'DELETE',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify({ password }),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (upstream.status === 401) {
      const response = proxyError(401, SESSION_ENDED);
      clearAuthCookies(response);
      return response;
    }
    if (!upstream.ok) return proxyError(upstream.status, backendError(responseBody, 'Akun belum dapat dihapus.'));
    const response = NextResponse.json({ message: 'Akun dan semua datanya sudah dihapus.' });
    clearAuthCookies(response);
    return response;
  } catch {
    return proxyError(502, 'Layanan belum dapat dihubungi. Coba lagi nanti.');
  }
}
