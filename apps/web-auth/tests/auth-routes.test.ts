import { afterEach, describe, expect, it, vi } from 'vitest';
import { NextRequest } from 'next/server';
import { POST as login } from '../src/app/api/auth/login/route';
import { POST as logout } from '../src/app/api/auth/logout/route';
import { POST as refresh } from '../src/app/api/auth/refresh/route';
import { POST as register } from '../src/app/api/auth/register/route';
import { POST as verifyCode } from '../src/app/api/auth/verify-code/route';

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

function challengeResponse(status = 200) {
  return new Response(JSON.stringify({
    success: true,
    data: { codeRequired: true, challengeId: 'challenge-1', email: 'rider@example.com', expiresIn: 600 },
  }), { status, headers: { 'Content-Type': 'application/json' } });
}

describe('NestJS auth route proxies', () => {
  it('login returns only the email-code challenge and sets no cookies', async () => {
    const fetchMock = vi.fn().mockResolvedValue(challengeResponse());
    vi.stubGlobal('fetch', fetchMock);
    const response = await login(request('/api/auth/login', { email: 'rider@example.com', password: 'password' }));

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({
      codeRequired: true, challengeId: 'challenge-1', email: 'rider@example.com',
      message: 'Kode 6 angka sudah dikirim ke email Anda.',
    });
    expect(response.cookies.getAll()).toEqual([]);
    expect(fetchMock.mock.calls[0][0]).toBe('http://localhost:3001/api/v1/auth/login');
  });

  it('login passes the backend error message through', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response(JSON.stringify({
      success: false, error: { code: 'INVALID_CREDENTIALS', message: 'Email atau kata sandi salah' },
    }), { status: 401 })));
    const response = await login(request('/api/auth/login', { email: 'rider@example.com', password: 'wrong' }));

    expect(response.status).toBe(401);
    expect(await response.json()).toEqual({ message: 'Email atau kata sandi salah' });
  });

  it('register also continues with the email-code challenge', async () => {
    const fetchMock = vi.fn().mockResolvedValue(challengeResponse(201));
    vi.stubGlobal('fetch', fetchMock);
    const response = await register(request('/api/auth/register', {
      name: 'Rider', email: 'rider@example.com', password: 'password123',
    }));

    expect(response.status).toBe(200);
    expect((await response.json()).challengeId).toBe('challenge-1');
    expect(response.cookies.getAll()).toEqual([]);
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('verify-code unwraps the session and only sends cookies, never token JSON', async () => {
    const fetchMock = vi.fn().mockResolvedValue(sessionResponse());
    vi.stubGlobal('fetch', fetchMock);
    const response = await verifyCode(request('/api/auth/verify-code', { challengeId: 'challenge-1', code: '123456' }));
    const json = await response.json();

    expect(response.status).toBe(200);
    expect(json).toEqual({ message: 'Login berhasil.' });
    expect(JSON.stringify(json)).not.toContain('access-token');
    expect(JSON.parse(fetchMock.mock.calls[0][1].body)).toEqual({ challengeId: 'challenge-1', code: '123456' });
    expect(response.cookies.get('mip_access_token')?.value).toBe('access-token');
    expect(response.cookies.get('mip_access_token')?.maxAge).toBe(900);
    expect(response.cookies.get('mip_refresh_token')?.maxAge).toBeGreaterThan(0);
  });

  it('verify-code keeps cookies unset when the code is wrong', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response(JSON.stringify({
      success: false, error: { code: 'INVALID_CODE', message: 'Kode salah atau sudah kedaluwarsa' },
    }), { status: 401 })));
    const response = await verifyCode(request('/api/auth/verify-code', { challengeId: 'challenge-1', code: '000000' }));

    expect(response.status).toBe(401);
    expect(response.cookies.getAll()).toEqual([]);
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
