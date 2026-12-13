import { NextResponse } from 'next/server';

/**
 * NestJS routes return the standard { success: true, data: ... } envelope. Session
 * data (verify-code, refresh) is { user, accessToken, refreshToken, tokenType, expiresIn };
 * expiresIn is the access TTL (15m). Login and register only return an email-code
 * challenge (see forwardCodeChallenge). Tokens never go to the browser in JSON.
 * Optional explicit expiry fields are supported for evolution.
 */
export const API_BASE_URL = (
  process.env.API_BASE_URL ?? 'http://localhost:3001/api/v1'
).replace(/\/$/, '');

export type TokenPayload = {
  accessToken?: unknown;
  refreshToken?: unknown;
  expiresIn?: unknown;
  expiresInSeconds?: unknown;
  accessTokenExpiresIn?: unknown;
  refreshTokenExpiresIn?: unknown;
  accessTokenExpiresAt?: unknown;
  refreshTokenExpiresAt?: unknown;
  data?: unknown;
  [key: string]: unknown;
};

export function getTokenPayload(value: unknown): TokenPayload | null {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null;
  const body = value as TokenPayload;
  if (typeof body.accessToken === 'string' || typeof body.refreshToken === 'string') return body;
  if (body.data && typeof body.data === 'object' && !Array.isArray(body.data)) {
    return getTokenPayload(body.data) ?? body.data as TokenPayload;
  }
  return body;
}

function numericSeconds(value: unknown): number | undefined {
  if (typeof value === 'number' && Number.isFinite(value) && value > 0) return value;
  return undefined;
}

function secondsUntil(value: unknown): number | undefined {
  if (typeof value !== 'string' && typeof value !== 'number') return undefined;
  const timestamp = typeof value === 'number'
    ? (value > 1e12 ? value : value * 1000)
    : Date.parse(value);
  if (!Number.isFinite(timestamp)) return undefined;
  return Math.max(0, Math.floor((timestamp - Date.now()) / 1000));
}

function tokenExpirySeconds(token: unknown): number | undefined {
  if (typeof token !== 'string') return undefined;
  const segments = token.split('.');
  if (segments.length !== 3) return undefined;
  try {
    const normalized = segments[1].replace(/-/g, '+').replace(/_/g, '/');
    const claims = JSON.parse(Buffer.from(normalized, 'base64').toString('utf8')) as { exp?: unknown };
    if (typeof claims.exp === 'number' && Number.isFinite(claims.exp)) {
      return Math.max(0, Math.floor(claims.exp - Date.now() / 1000));
    }
  } catch {
    return undefined;
  }
  return undefined;
}

function expirySeconds(payload: TokenPayload, type: 'access' | 'refresh'): number | undefined {
  if (type === 'access') {
    return numericSeconds(payload.accessTokenExpiresIn)
      ?? secondsUntil(payload.accessTokenExpiresAt)
      ?? numericSeconds(payload.expiresInSeconds)
      ?? numericSeconds(payload.expiresIn)
      ?? 15 * 60;
  }

  const explicit = numericSeconds(payload.refreshTokenExpiresIn)
    ?? secondsUntil(payload.refreshTokenExpiresAt)
    ?? tokenExpirySeconds(payload.refreshToken);
  if (explicit !== undefined) return explicit;

  // Generic `expiresIn` conventionally describes access tokens. Don't apply it to
  // refresh cookies; absent a refresh lifetime, use a browser-session cookie rather
  // than inventing the 30-day default mentioned as a less-preferred fallback.
  return undefined;
}

export function safeAuthResponse(value: unknown): unknown {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return value;
  const source = value as Record<string, unknown>;
  const safe = { ...source };
  delete safe.accessToken;
  delete safe.refreshToken;
  if (safe.data && typeof safe.data === 'object' && !Array.isArray(safe.data)) {
    safe.data = safeAuthResponse(safe.data);
  }
  return safe;
}

export function setAuthCookies(response: NextResponse, payload: TokenPayload): void {
  const secure = process.env.NODE_ENV === 'production';
  const accessToken = payload.accessToken;
  const refreshToken = payload.refreshToken;

  if (typeof accessToken === 'string' && accessToken.length > 0) {
    response.cookies.set('mip_access_token', accessToken, {
      httpOnly: true,
      secure,
      sameSite: 'lax',
      path: '/',
      maxAge: expirySeconds(payload, 'access'),
    });
  }
  if (typeof refreshToken === 'string' && refreshToken.length > 0) {
    response.cookies.set('mip_refresh_token', refreshToken, {
      httpOnly: true,
      secure,
      sameSite: 'lax',
      path: '/',
      maxAge: expirySeconds(payload, 'refresh'),
    });
  }
}

export function clearAuthCookies(response: NextResponse): void {
  for (const name of ['mip_access_token', 'mip_refresh_token']) {
    response.cookies.set(name, '', {
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'lax',
      path: '/',
      maxAge: 0,
      expires: new Date(0),
    });
  }
}

export function authEnvelopeData(value: unknown): unknown {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return value;
  const envelope = value as Record<string, unknown>;
  return envelope.success === true && Object.prototype.hasOwnProperty.call(envelope, 'data')
    ? envelope.data
    : value;
}

export async function readJson(response: Response): Promise<unknown> {
  try {
    return await response.json();
  } catch {
    return null;
  }
}

export function backendError(body: unknown, fallback: string): string {
  if (body && typeof body === 'object' && !Array.isArray(body)) {
    const value = body as Record<string, unknown>;
    const error = value.error && typeof value.error === 'object' && !Array.isArray(value.error)
      ? (value.error as Record<string, unknown>).message
      : value.error;
    const message = error ?? value.message ?? (value.data as Record<string, unknown> | undefined)?.message;
    if (typeof message === 'string') return message;
    if (Array.isArray(message) && message.every((item) => typeof item === 'string')) return message.join(', ');
  }
  return fallback;
}

export function proxyError(status: number, message: string): NextResponse {
  return NextResponse.json({ message }, { status });
}

/**
 * Login and register no longer return tokens: the API emails a 6-digit code and answers
 * { codeRequired, challengeId, email, expiresIn }. The browser only needs the challenge id
 * to send the code to /api/auth/verify-code, which then sets the session cookies.
 */
export async function forwardCodeChallenge(path: '/auth/login' | '/auth/register' | '/auth/resend-code', body: unknown, fallback: string): Promise<NextResponse> {
  try {
    const upstream = await fetch(`${API_BASE_URL}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(body),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (!upstream.ok) return proxyError(upstream.status, backendError(responseBody, fallback));
    const data = authEnvelopeData(responseBody) as Record<string, unknown> | null;
    if (!data || data.codeRequired !== true || typeof data.challengeId !== 'string') {
      return proxyError(502, 'Respons backend belum sesuai kontrak kode email.');
    }
    return NextResponse.json({
      codeRequired: true,
      challengeId: data.challengeId,
      email: data.email,
      message: 'Kode 6 angka sudah dikirim ke email Anda.',
    });
  } catch {
    return proxyError(502, 'Layanan belum dapat dihubungi. Coba lagi nanti.');
  }
}

export async function readJsonObject(request: Request): Promise<Record<string, unknown> | null> {
  try {
    const body = await request.json();
    return body && typeof body === 'object' && !Array.isArray(body) ? body as Record<string, unknown> : null;
  } catch {
    return null;
  }
}

/**
 * Calls an API route that answers with a session (verify-code, demo) and keeps the tokens
 * in HttpOnly cookies; the browser JSON only gets { message }.
 */
export async function forwardSession(path: '/auth/verify-code' | '/auth/demo', body: unknown, fallback: string): Promise<NextResponse> {
  try {
    const upstream = await fetch(`${API_BASE_URL}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(body ?? {}),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (!upstream.ok) return proxyError(upstream.status, backendError(responseBody, fallback));
    const tokenPayload = getTokenPayload(authEnvelopeData(responseBody));
    if (!tokenPayload || typeof tokenPayload.accessToken !== 'string' || typeof tokenPayload.refreshToken !== 'string') {
      return proxyError(502, 'Respons token backend belum sesuai kontrak.');
    }
    const response = NextResponse.json({ message: 'Login berhasil.' });
    setAuthCookies(response, tokenPayload);
    return response;
  } catch {
    return proxyError(502, 'Layanan belum dapat dihubungi. Coba lagi nanti.');
  }
}

/** Forgot/reset password: no session is created here, so only the API's message is passed on. */
export async function forwardMessage(path: '/auth/forgot-password' | '/auth/reset-password', body: unknown, fallback: string, success: string): Promise<NextResponse> {
  try {
    const upstream = await fetch(`${API_BASE_URL}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(body),
      cache: 'no-store',
    });
    const responseBody = await readJson(upstream);
    if (!upstream.ok) return proxyError(upstream.status, backendError(responseBody, fallback));
    const data = authEnvelopeData(responseBody) as Record<string, unknown> | null;
    const message = data && typeof data.message === 'string' ? data.message : success;
    return NextResponse.json({ message });
  } catch {
    return proxyError(502, 'Layanan belum dapat dihubungi. Coba lagi nanti.');
  }
}
