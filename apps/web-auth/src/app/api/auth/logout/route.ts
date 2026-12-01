import { NextRequest, NextResponse } from 'next/server';
import { API_BASE_URL, clearAuthCookies, readJson } from '@/lib/auth';

export const runtime = 'nodejs';

export async function POST(request: NextRequest) {
  const refreshToken = request.cookies.get('mip_refresh_token')?.value;
  let logoutConfirmed = !refreshToken;

  if (refreshToken) {
    try {
      const upstream = await fetch(`${API_BASE_URL}/auth/logout`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        // NestJS auth contract accepts the refresh token for server-side revocation.
        body: JSON.stringify({ refreshToken }),
        cache: 'no-store',
      });
      await readJson(upstream);
      logoutConfirmed = upstream.ok;
    } catch {
      logoutConfirmed = false;
    }
  }

  // Always remove browser credentials, even if revocation fails upstream.
  const response = NextResponse.json(
    logoutConfirmed
      ? { message: 'Anda berhasil keluar.' }
      : { message: 'Sesi lokal dihapus, tetapi server belum dapat mengonfirmasi logout.' },
    { status: logoutConfirmed ? 200 : 502 },
  );
  clearAuthCookies(response);
  return response;
}
