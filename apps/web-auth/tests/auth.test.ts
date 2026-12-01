import { describe, expect, it, vi, afterEach } from 'vitest';
import { NextResponse } from 'next/server';
import { authEnvelopeData, backendError, clearAuthCookies, getTokenPayload, setAuthCookies } from '../src/lib/auth';

afterEach(() => {
  vi.unstubAllEnvs();
});

describe('auth cookie contract', () => {
  it('unwraps the NestJS response envelope and token payload', () => {
    const envelope = { success: true, data: { user: { id: 'u1' }, accessToken: 'a', refreshToken: 'r', expiresIn: 900 } };
    const data = authEnvelopeData(envelope);
    expect(getTokenPayload(data)?.accessToken).toBe('a');
    expect(getTokenPayload(envelope)?.accessToken).toBe('a');
    expect(authEnvelopeData({ success: false, error: { message: 'bad' } })).toEqual({ success: false, error: { message: 'bad' } });
    expect(getTokenPayload(null)).toBeNull();
  });

  it('reads errors from NestJS error envelopes', () => {
    expect(backendError({ success: false, error: { code: 'INVALID_CREDENTIALS', message: 'Email or password is incorrect' } }, 'fallback'))
      .toBe('Email or password is incorrect');
  });

  it('sets HttpOnly, SameSite=Lax cookies with known expiry values', () => {
    vi.stubEnv('NODE_ENV', 'production');
    const response = NextResponse.json({ ok: true });
    setAuthCookies(response, { accessToken: 'a', refreshToken: 'r', expiresIn: 900, refreshTokenExpiresIn: 3600 });
    const cookies = response.cookies.getAll();
    const access = cookies.find((cookie) => cookie.name === 'mip_access_token');
    const refresh = cookies.find((cookie) => cookie.name === 'mip_refresh_token');
    expect(access?.httpOnly).toBe(true);
    expect(access?.secure).toBe(true);
    expect(access?.sameSite).toBe('lax');
    expect(access?.path).toBe('/');
    expect(access?.maxAge).toBe(900);
    expect(refresh?.maxAge).toBe(3600);
  });

  it('does not invent a refresh lifetime if backend omitted one', () => {
    const response = NextResponse.json({ ok: true });
    setAuthCookies(response, { accessToken: 'a', refreshToken: 'r', expiresIn: 900 });
    expect(response.cookies.get('mip_refresh_token')?.maxAge).toBeUndefined();
  });

  it('clears cookies using matching path and security attributes', () => {
    const response = NextResponse.json({ ok: true });
    clearAuthCookies(response);
    expect(response.cookies.getAll().map((cookie) => cookie.name)).toEqual(['mip_access_token', 'mip_refresh_token']);
    expect(response.cookies.get('mip_access_token')?.maxAge).toBe(0);
  });
});
