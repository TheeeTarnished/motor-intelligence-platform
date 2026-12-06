import * as bcrypt from 'bcryptjs';
import { AuthService, CODE_POLICY, DEMO_EMAIL, MAX_CODE_ATTEMPTS } from './auth.service';

describe('AuthService refresh rotation', () => {
  const user = { id: 'user-id', email: 'owner@example.test', name: 'Owner', role: 'owner', isActive: true };

  function fixture() {
    const stored = new Map<string, any>();
    let nextId = 0;
    const tx: any = {
      refreshToken: {
        findUnique: jest.fn(async ({ where }: any) => stored.get(where.id) ?? null),
        create: jest.fn(async ({ data }: any) => { stored.set(data.id, data); return data; }),
        updateMany: jest.fn(async ({ where, data }: any) => {
          const current = stored.get(where.id);
          if (!current || current.revokedAt || current.tokenHash !== where.tokenHash) return { count: 0 };
          Object.assign(current, data);
          return { count: 1 };
        }),
      },
      user: { findUnique: jest.fn(async () => user) },
    };
    const prisma: any = {
      db: {
        ...tx,
        $transaction: jest.fn(async (callback: (client: any) => unknown) => callback(tx)),
      },
    };
    const jwt: any = {
      sign: jest.fn((payload: any) => `access.${payload.sub}.${++nextId}`),
    };
    const config: any = { get: jest.fn(() => 'r'.repeat(48)) };
    const service = new AuthService(prisma, jwt, config, { sendCode: jest.fn() } as any);
    return { service, prisma, tx, stored };
  }

  it('rotates refresh token, hashes persisted token, and rejects replay', async () => {
    const { service, prisma, stored } = fixture();
    const issued = await (service as any).issueSession(user);
    expect(typeof issued.refreshToken).toBe('string');
    const originalRow = [...stored.values()][0];
    expect(originalRow.tokenHash).not.toBe(issued.refreshToken);
    expect(originalRow.revokedAt).toBeUndefined();

    const rotated = await service.refresh(issued.refreshToken);
    expect(rotated.accessToken).toBeTruthy();
    expect(rotated.refreshToken).not.toBe(issued.refreshToken);
    expect(originalRow.revokedAt).toBeInstanceOf(Date);
    await expect(service.refresh(issued.refreshToken)).rejects.toThrow();
    expect(prisma.db.$transaction).toHaveBeenCalled();
  });
});

/** In-memory stand-in for the tables the email-code flow touches. */
function codeFixture(env: Record<string, string> = {}) {
  const users = new Map<string, any>();
  const codes: any[] = [];
  const refreshTokens: any[] = [];
  const sent: { to: string; code: string; purpose: string }[] = [];
  const matches = (row: any, where: any) => Object.entries(where).every(([key, value]: [string, any]) => {
    if (value && typeof value === 'object' && !(value instanceof Date)) {
      if ('lt' in value) return row[key] < value.lt;
      if ('gt' in value) return row[key] > value.gt;
    }
    return (row[key] ?? null) === value;
  });
  const apply = (row: any, data: any) => {
    for (const [key, value] of Object.entries<any>(data)) {
      row[key] = value && typeof value === 'object' && 'increment' in value ? row[key] + value.increment : value;
    }
  };
  const db: any = {
    user: {
      findUnique: jest.fn(async ({ where }: any) =>
        (where.id ? users.get(where.id) : [...users.values()].find((u) => u.email === where.email)) ?? null),
      create: jest.fn(async ({ data }: any) => {
        const row = { id: `u${users.size + 1}`, role: 'owner', isActive: true, phone: null, emailVerifiedAt: null, sessionsRevokedAt: null, createdAt: new Date(), ...data };
        users.set(row.id, row);
        return row;
      }),
      update: jest.fn(async ({ where, data }: any) => { const row = users.get(where.id); apply(row, data); return row; }),
    },
    emailCode: {
      create: jest.fn(async ({ data }: any) => { const row = { attempts: 0, usedAt: null, createdAt: new Date(), ...data }; codes.push(row); return row; }),
      findUnique: jest.fn(async ({ where, include }: any) => {
        const row = codes.find((c) => c.id === where.id);
        return row ? { ...row, ...(include?.user ? { user: users.get(row.userId) } : {}) } : null;
      }),
      findFirst: jest.fn(async ({ where }: any) => [...codes].reverse().find((c) => matches(c, where)) ?? null),
      updateMany: jest.fn(async ({ where, data }: any) => {
        const rows = codes.filter((c) => matches(c, where));
        rows.forEach((row) => apply(row, data));
        return { count: rows.length };
      }),
      count: jest.fn(async ({ where }: any) => codes.filter((c) => matches(c, where)).length),
    },
    refreshToken: {
      create: jest.fn(async ({ data }: any) => { refreshTokens.push({ revokedAt: null, ...data }); return data; }),
      updateMany: jest.fn(async ({ where, data }: any) => {
        const rows = refreshTokens.filter((t) => matches(t, where));
        rows.forEach((row) => apply(row, data));
        return { count: rows.length };
      }),
    },
    $transaction: jest.fn(async (ops: any) => (Array.isArray(ops) ? Promise.all(ops) : ops(db))),
  };
  const jwt: any = { sign: jest.fn(() => 'access-token') };
  const values: Record<string, string> = { AUTH_REFRESH_TOKEN_SECRET: 'r'.repeat(48), ...env };
  const config: any = { get: jest.fn((key: string) => values[key]) };
  const mail: any = { sendCode: jest.fn(async (m: any) => { sent.push({ to: m.to, code: m.code, purpose: m.purpose }); }) };
  const service = new AuthService({ db } as any, jwt, config, mail);
  const lastCode = () => sent[sent.length - 1].code;
  const wrong = (code: string) => (code === '000000' ? '111111' : '000000');
  return { service, users, codes, refreshTokens, sent, lastCode, wrong };
}

describe('AuthService email codes', () => {
  const account = { name: 'Budi', email: 'Budi@Example.test', password: 'rahasia123' };

  it('register sends a code instead of a session, and the code signs in once', async () => {
    const f = codeFixture();
    const challenge = await f.service.register(account);
    expect(challenge).toMatchObject({ codeRequired: true, email: 'budi@example.test' });
    expect(challenge).not.toHaveProperty('accessToken');
    expect(f.codes[0].codeHash).not.toContain(f.lastCode());

    const session = await f.service.verifyCode({ challengeId: challenge.challengeId, code: f.lastCode() });
    expect(session.accessToken).toBe('access-token');
    expect(session.user).not.toHaveProperty('passwordHash');
    expect([...f.users.values()][0].emailVerifiedAt).toBeInstanceOf(Date);
    await expect(f.service.verifyCode({ challengeId: challenge.challengeId, code: f.lastCode() })).rejects.toThrow('Kode salah');
  });

  it('login needs the right password before any code is sent', async () => {
    const f = codeFixture();
    await f.service.register(account);
    await expect(f.service.login({ email: account.email, password: 'salah-sandi' })).rejects.toThrow('Email atau kata sandi salah');
    expect(f.sent).toHaveLength(1);
    const challenge = await f.service.login({ email: account.email, password: account.password });
    expect(f.sent).toHaveLength(2);
    await expect(f.service.verifyCode({ challengeId: challenge.challengeId, code: f.lastCode() })).resolves.toHaveProperty('refreshToken');
  });

  it(`a code dies after ${MAX_CODE_ATTEMPTS} wrong tries, even when the right one follows`, async () => {
    const f = codeFixture();
    const { challengeId } = await f.service.register(account);
    const right = f.lastCode();
    for (let i = 0; i < MAX_CODE_ATTEMPTS; i++) {
      await expect(f.service.verifyCode({ challengeId, code: f.wrong(right) })).rejects.toThrow();
    }
    await expect(f.service.verifyCode({ challengeId, code: right })).rejects.toThrow('Kode salah');
  });

  it('an expired code is refused', async () => {
    const f = codeFixture();
    const { challengeId } = await f.service.register(account);
    f.codes[0].expiresAt = new Date(Date.now() - 1000);
    await expect(f.service.verifyCode({ challengeId, code: f.lastCode() })).rejects.toThrow('Kode salah');
  });

  it('resend retires the old code and is limited per hour', async () => {
    const f = codeFixture();
    const first = await f.service.register(account);
    const oldCode = f.lastCode();
    const second = await f.service.resendCode(first.challengeId);
    await expect(f.service.verifyCode({ challengeId: first.challengeId, code: oldCode })).rejects.toThrow();
    for (let i = 2; i < CODE_POLICY.sign_in.perHour; i++) await f.service.resendCode(second.challengeId);
    await expect(f.service.resendCode(second.challengeId)).rejects.toThrow('Terlalu banyak');
  });

  it('forgot password answers the same for unknown emails and sends nothing', async () => {
    const f = codeFixture();
    const unknown = await f.service.forgotPassword({ email: 'nobody@example.test' });
    await f.service.register(account);
    const known = await f.service.forgotPassword({ email: account.email });
    expect(known).toEqual(unknown);
    expect(f.sent.map((s) => s.purpose)).toEqual(['sign_in', 'reset_password']);
  });

  it('reset password changes the password, signs out every session and is single use', async () => {
    const f = codeFixture();
    const { challengeId } = await f.service.register(account);
    await f.service.verifyCode({ challengeId, code: f.lastCode() });
    await f.service.forgotPassword({ email: account.email });
    const code = f.lastCode();
    await f.service.resetPassword({ email: account.email, code, password: 'sandiBaru456' });
    const user = [...f.users.values()][0];
    expect(await bcrypt.compare('sandiBaru456', user.passwordHash)).toBe(true);
    expect(user.sessionsRevokedAt).toBeInstanceOf(Date);
    expect(f.refreshTokens.every((t) => t.revokedAt instanceof Date)).toBe(true);
    await expect(f.service.resetPassword({ email: account.email, code, password: 'lainLagi789' })).rejects.toThrow('Kode salah');
  });

  it('forgot password is limited to 3 codes per hour without changing the answer', async () => {
    const f = codeFixture();
    await f.service.register(account);
    for (let i = 0; i < CODE_POLICY.reset_password.perHour + 2; i++) await f.service.forgotPassword({ email: account.email });
    expect(f.sent.filter((s) => s.purpose === 'reset_password')).toHaveLength(CODE_POLICY.reset_password.perHour);
  });

  it('demo signs in without a code outside production, never by password, and is off in production', async () => {
    const f = codeFixture({ NODE_ENV: 'development' });
    const session = await f.service.demo();
    expect(session.user.email).toBe(DEMO_EMAIL);
    expect(f.sent).toHaveLength(0);
    await expect(f.service.login({ email: DEMO_EMAIL, password: 'DemoPass123' })).rejects.toThrow();
    await f.service.forgotPassword({ email: DEMO_EMAIL });
    expect(f.sent).toHaveLength(0);
    await expect(codeFixture({ NODE_ENV: 'production' }).service.demo()).rejects.toThrow('Akun demo');
    await expect(codeFixture({ NODE_ENV: 'production', AUTH_DEMO_ENABLED: 'true' }).service.demo()).resolves.toHaveProperty('accessToken');
  });
});
