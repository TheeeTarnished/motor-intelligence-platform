import { NextRequest, NextResponse } from 'next/server';
import { API_BASE_URL, authEnvelopeData, backendError, getTokenPayload, readJson } from '@/lib/auth';

export const runtime = 'nodejs';

export async function POST(request: NextRequest) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ message: 'Data registrasi tidak valid.' }, { status: 400 });
  }

  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    return NextResponse.json({ message: 'Data registrasi tidak valid.' }, { status: 400 });
  }

  try {
    const upstream = await fetch(`${API_BASE_URL}/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(body),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (!upstream.ok) {
      return NextResponse.json(
        { message: backendError(responseBody, 'Registrasi gagal. Silakan coba lagi.') },
        { status: upstream.status },
      );
    }

    // NestJS register auto-issues a session, but the web registration flow remains
    // manual-login: revoke that one-time refresh token so no untracked session lives
    // on the backend, then return success without creating browser auth cookies.
    const payload = getTokenPayload(authEnvelopeData(responseBody));
    if (payload && typeof payload.refreshToken === 'string') {
      try {
        const logoutResponse = await fetch(`${API_BASE_URL}/auth/logout`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
          body: JSON.stringify({ refreshToken: payload.refreshToken }),
          cache: 'no-store',
        });
        await readJson(logoutResponse);
      } catch {
        // Account creation succeeded. User can log in manually; backend cleanup is best effort.
      }
    }
    return NextResponse.json({ message: 'Akun berhasil dibuat. Silakan masuk dengan akun Anda.' }, {
      status: upstream.status,
    });
  } catch {
    return NextResponse.json(
      { message: 'Layanan belum dapat dihubungi. Coba lagi nanti.' },
      { status: 502 },
    );
  }
}
