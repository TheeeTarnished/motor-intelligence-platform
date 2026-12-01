import { afterEach, describe, expect, it, vi } from 'vitest';
import { NextRequest } from 'next/server';
import { POST as login } from '../src/app/api/auth/login/route';
import { POST as logout } from '../src/app/api/auth/logout/route';
import { POST as refresh } from '../src/app/api/auth/refresh/route';
import { POST as register } from '../src/app/api/auth/register/route';

afterEach(() => {
  vi.unstubAllGlobals();
  vi.unstubAllEnvs();
});

function request(path: string, body?: unknown, cookie?: string) {
  return new NextRequest(`http://localhost${path}`, {
    method: 'POST',
    headers: {
      ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
      ...(cookie ? { Cookie: cookie } : {}),
    },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
}

function sessionResponse() {
  return new Response(JSON.stringify({
    success: true,
    data: {
      user: { id: 'user-1', email: 'rider@example.com' },
      accessToken: 'access-token',
      refreshToken: 'eyJhbGciOiJub25lIn0.eyJleHAiOjQ3MzM1MTg0MDB9.signature',
      tokenType: 'Bearer',
      expiresIn: 900,
    },
  }), { status: 200, headers: { 'Content-Type': 'application/json' } });
}

describe('NestJS auth route proxies', () => {
  it('login unwraps the envelope and only sends cookies, never token JSON', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(sessionResponse()));
    const response = await login(request('/api/auth/login', { email: 'rider@example.com', password: 'password' }));
    const json = await response.json();

    expect(response.status).toBe(200);
    expect(json).toEqual({ message: 'Login berhasil.' });
    expect(JSON.stringify(json)).not.toContain('access-token');
    expect(response.cookies.get('mip_access_token')?.value).toBe('access-token');
    expect(response.cookies.get('mip_access_token')?.maxAge).toBe(900);
    expect(response.cookies.get('mip_refresh_token')?.maxAge).toBeGreaterThan(0);
  });

  it('register revokes the auto-issued backend session and returns manual-login success', async () => {
    const fetchMock = vi.fn()
      .mockResolvedValueOnce(sessionResponse())
      .mockResolvedValueOnce(new Response(JSON.stringify({ success: true, data: { loggedOut: true } }), { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);
    const response = await register(request('/api/auth/register', {
      name: 'Rider', email: 'rider@example.com', password: 'password123',
    }));

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ message: 'Akun berhasil dibuat. Silakan masuk dengan akun Anda.' });
    expect(response.cookies.get('mip_access_token')).toBeUndefined();
    expect(fetchMock).toHaveBeenCalledTimes(2);
    expect(fetchMock.mock.calls[1][0]).toBe('http://localhost:3001/api/v1/auth/logout');
    expect(JSON.parse(fetchMock.mock.calls[1][1].body)).toEqual({
      refreshToken: 'eyJhbGciOiJub25lIn0.eyJleHAiOjQ3MzM1MTg0MDB9.signature',
    });
  });

  it('refresh forwards the refresh cookie and replaces the session cookies', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(sessionResponse()));
    const response = await refresh(request('/api/auth/refresh', undefined, 'mip_refresh_token=old-refresh'));

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ message: 'Sesi diperbarui.' });
    expect(response.cookies.get('mip_access_token')?.value).toBe('access-token');
  });

  it('logout sends the refresh cookie and clears both cookies even if backend fails', async () => {
    const fetchMock = vi.fn().mockRejectedValue(new Error('backend unavailable'));
    vi.stubGlobal('fetch', fetchMock);
    const response = await logout(request('/api/auth/logout', undefined, 'mip_refresh_token=refresh-token'));

    expect(fetchMock).toHaveBeenCalledWith('http://localhost:3001/api/v1/auth/logout', expect.objectContaining({
      method: 'POST',
      body: JSON.stringify({ refreshToken: 'refresh-token' }),
    }));
    expect(response.status).toBe(502);
    expect(response.cookies.getAll().map((cookie) => cookie.name)).toEqual(['mip_access_token', 'mip_refresh_token']);
    expect(response.cookies.get('mip_access_token')?.maxAge).toBe(0);
    expect(response.cookies.get('mip_refresh_token')?.maxAge).toBe(0);
  });
});
