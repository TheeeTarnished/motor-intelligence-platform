import { ForbiddenException } from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { DEMO_EMAIL } from '../auth/auth.service';
import { UsersService } from './users.service';

describe('UsersService.deleteAccount', () => {
  async function fixture(email = 'owner@example.test') {
    const row = { id: 'user-id', email, passwordHash: await bcrypt.hash('benar123', 4) };
    const prisma: any = {
      db: {
        user: {
          findUnique: jest.fn(async () => row),
          delete: jest.fn(async () => row),
        },
      },
    };
    return { service: new UsersService(prisma), prisma };
  }

  it('deletes the account when the password matches', async () => {
    const { service, prisma } = await fixture();
    await expect(service.deleteAccount('user-id', 'benar123')).resolves.toEqual({ deleted: true });
    expect(prisma.db.user.delete).toHaveBeenCalledWith({ where: { id: 'user-id' } });
  });

  it('refuses a wrong password and keeps the account', async () => {
    const { service, prisma } = await fixture();
    await expect(service.deleteAccount('user-id', 'salah')).rejects.toBeInstanceOf(ForbiddenException);
    expect(prisma.db.user.delete).not.toHaveBeenCalled();
  });

  it('never deletes the shared demo account', async () => {
    const { service, prisma } = await fixture(DEMO_EMAIL);
    await expect(service.deleteAccount('user-id', 'benar123')).rejects.toMatchObject({ response: { code: 'DEMO_ACCOUNT' } });
    expect(prisma.db.user.delete).not.toHaveBeenCalled();
  });
});
