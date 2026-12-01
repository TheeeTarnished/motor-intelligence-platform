import { AuthService } from './auth.service';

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
    const service = new AuthService(prisma, jwt, config);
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
