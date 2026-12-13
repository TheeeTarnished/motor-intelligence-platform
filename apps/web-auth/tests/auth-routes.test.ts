import { afterEach, describe, expect, it, vi } from 'vitest';
import { NextRequest } from 'next/server';
import { POST as login } from '../src/app/api/auth/login/route';
import { POST as logout } from '../src/app/api/auth/logout/route';
import { POST as refresh } from '../src/app/api/auth/refresh/route';
import { POST as register } from '../src/app/api/auth/register/route';
import { POST as verifyCode } from '../src/app/api/auth/verify-code/route';
import { POST as demo } from '../src/app/api/auth/demo/route';
import { POST as resendCode } from '../src/app/api/auth/resend-code/route';
import { POST as forgotPassword } from '../src/app/api/auth/forgot-password/route';
import { POST as resetPassword } from '../src/app/api/auth/reset-password/route';
import { POST as deleteAccount } from '../src/app/api/auth/delete-account/route';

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

  it('demo signs in through cookies only and passes "disabled" through', async () => {
    const fetchMock = vi.fn().mockResolvedValue(sessionResponse());
    vi.stubGlobal('fetch', fetchMock);
    const response = await demo();
    const json = await response.json();

    expect(response.status).toBe(200);
    expect(json).toEqual({ message: 'Login berhasil.' });
    expect(fetchMock.mock.calls[0][0]).toBe('http://localhost:3001/api/v1/auth/demo');
    expect(response.cookies.get('mip_access_token')?.value).toBe('access-token');

    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response(JSON.stringify({
      success: false, error: { code: 'DEMO_DISABLED', message: 'Akun demo tidak tersedia' },
    }), { status: 403 })));
    const disabled = await demo();
    expect(disabled.status).toBe(403);
    expect(await disabled.json()).toEqual({ message: 'Akun demo tidak tersedia' });
    expect(disabled.cookies.getAll()).toEqual([]);
  });

  it('resend-code forwards only the challenge id and returns the new challenge', async () => {
    const fetchMock = vi.fn().mockResolvedValue(challengeResponse());
    vi.stubGlobal('fetch', fetchMock);
    const response = await resendCode(request('/api/auth/resend-code', { challengeId: 'old', extra: 'x' }));

    expect(response.status).toBe(200);
    expect((await response.json()).challengeId).toBe('challenge-1');
    expect(fetchMock.mock.calls[0][0]).toBe('http://localhost:3001/api/v1/auth/resend-code');
    expect(JSON.parse(fetchMock.mock.calls[0][1].body)).toEqual({ challengeId: 'old' });
    expect(response.cookies.getAll()).toEqual([]);
  });

  it('forgot-password forwards the email and returns the neutral API message', async () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify({
      success: true, data: { sent: true, message: 'Jika email terdaftar, kode atur ulang kata sandi sudah dikirim.' },
    }), { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);
    const response = await forgotPassword(request('/api/auth/forgot-password', { email: 'rider@example.com' }));

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ message: 'Jika email terdaftar, kode atur ulang kata sandi sudah dikirim.' });
    expect(JSON.parse(fetchMock.mock.calls[0][1].body)).toEqual({ email: 'rider@example.com' });
  });

  it('reset-password sends email, code and password, sets no cookies, and passes errors through', async () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify({
      success: true, data: { reset: true, message: 'Kata sandi sudah diganti. Silakan masuk dengan kata sandi baru.' },
    }), { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);
    const body = { email: 'rider@example.com', code: '123456', password: 'newpassword1' };
    const response = await resetPassword(request('/api/auth/reset-password', body));

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ message: 'Kata sandi sudah diganti. Silakan masuk dengan kata sandi baru.' });
    expect(JSON.parse(fetchMock.mock.calls[0][1].body)).toEqual(body);
    expect(response.cookies.getAll()).toEqual([]);

    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response(JSON.stringify({
      success: false, error: { code: 'INVALID_CODE', message: 'Kode salah atau sudah kedaluwarsa' },
    }), { status: 401 })));
    const wrong = await resetPassword(request('/api/auth/reset-password', { ...body, code: '000000' }));
    expect(wrong.status).toBe(401);
    expect(await wrong.json()).toEqual({ message: 'Kode salah atau sudah kedaluwarsa' });
  });

  it('deletes the account with the access cookie and clears both cookies', async () => {
    const fetchMock = vi.fn().mockResolvedValue(new Response(JSON.stringify({ success: true, data: { deleted: true } }), { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);
    const response = await deleteAccount(request('/api/auth/delete-account', { password: 'rahasia123' }, 'mip_access_token=access-1; mip_refresh_token=refresh-1'));
    expect(response.status).toBe(200);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toBe('http://localhost:3001/api/v1/users/me');
    expect(init.method).toBe('DELETE');
    expect(init.headers.Authorization).toBe('Bearer access-1');
    expect(JSON.parse(init.body)).toEqual({ password: 'rahasia123' });
    const cookies = response.headers.getSetCookie().join('\n');
    expect(cookies).toMatch(/mip_access_token=;/);
    expect(cookies).toMatch(/mip_refresh_token=;/);
  });

  it('refreshes an expired access cookie before deleting', async () => {
    const fetchMock = vi.fn()
      .mockResolvedValueOnce(sessionResponse())
      .mockResolvedValueOnce(new Response(JSON.stringify({ success: true, data: { deleted: true } }), { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);
    const response = await deleteAccount(request('/api/auth/delete-account', { password: 'rahasia123' }, 'mip_refresh_token=refresh-1'));
    expect(response.status).toBe(200);
    expect(fetchMock.mock.calls[0][0]).toBe('http://localhost:3001/api/v1/auth/refresh');
    expect(fetchMock.mock.calls[1][1].headers.Authorization).toBe('Bearer access-token');
  });

  it('keeps the session and shows the API message on a wrong password', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(new Response(JSON.stringify({
      success: false, error: { code: 'INVALID_PASSWORD', message: 'Kata sandi salah' },
    }), { status: 403 })));
    const response = await deleteAccount(request('/api/auth/delete-account', { password: 'salah' }, 'mip_access_token=access-1'));
    expect(response.status).toBe(403);
    await expect(response.json()).resolves.toEqual({ message: 'Kata sandi salah' });
    expect(response.headers.getSetCookie()).toEqual([]);
  });

  it('asks to sign in again without any session cookie', async () => {
    const fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);
    const response = await deleteAccount(request('/api/auth/delete-account', { password: 'rahasia123' }));
    expect(response.status).toBe(401);
    expect(fetchMock).not.toHaveBeenCalled();
  });
});
