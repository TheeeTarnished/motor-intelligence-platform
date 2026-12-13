import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { DEMO_EMAIL } from '../auth/auth.service';
import { MAX_PHOTO_BYTES, detectImageType } from '../photos/photos.service';
import { PrismaService } from '../common/prisma.service';
import { UpdateMeDto } from './users.dto';

const userSelect = {
  id: true, name: true, email: true, phone: true, role: true, isActive: true, createdAt: true, updatedAt: true,
  avatar: { select: { updatedAt: true } },
};

/** Flattens the avatar relation to `avatarUpdatedAt` so clients can cache-bust the image. */
function withAvatar<T extends { avatar?: { updatedAt: Date } | null }>(user: T) {
  const { avatar, ...rest } = user;
  return { ...rest, avatarUpdatedAt: avatar?.updatedAt ?? null };
}

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async me(userId: string) {
    const user = await this.prisma.db.user.findUnique({ where: { id: userId }, select: userSelect });
    if (!user) throw new NotFoundException();
    return withAvatar(user);
  }

  async update(userId: string, dto: UpdateMeDto) {
    if (dto.email) {
      const email = dto.email.trim().toLowerCase();
      const existing = await this.prisma.db.user.findUnique({ where: { email } });
      if (existing && existing.id !== userId) throw new ConflictException({ code: 'EMAIL_IN_USE', message: 'Email is already registered' });
      dto.email = email;
    }
    return withAvatar(await this.prisma.db.user.update({
      where: { id: userId },
      data: { ...dto, name: dto.name?.trim() },
      select: userSelect,
    }));
  }

  /**
   * Deletes the user row; the schema cascades motorcycles, history, trips, diagnostics,
   * notifications, avatar and refresh tokens, and sets audit log actors to null.
   * Access tokens stop working at once because JwtStrategy looks the user up on every request.
   */
  async deleteAccount(userId: string, password: string) {
    const user = await this.prisma.db.user.findUnique({ where: { id: userId }, select: { email: true, passwordHash: true } });
    if (!user) throw new NotFoundException();
    if (user.email === DEMO_EMAIL) {
      throw new ForbiddenException({ code: 'DEMO_ACCOUNT', message: 'Akun demo tidak dapat dihapus' });
    }
    if (!(await bcrypt.compare(password, user.passwordHash))) {
      throw new ForbiddenException({ code: 'INVALID_PASSWORD', message: 'Kata sandi salah' });
    }
    await this.prisma.db.user.delete({ where: { id: userId } });
    return { deleted: true };
  }

  /** Same validation as service proof photos: JPG/PNG/WebP by content, max 5 MB. */
  async setAvatar(userId: string, file?: { buffer: Buffer }) {
    if (!file?.buffer?.length) throw new BadRequestException({ code: 'PHOTO_REQUIRED', message: 'Upload one image in the "photo" field' });
    if (file.buffer.length > MAX_PHOTO_BYTES) throw new BadRequestException({ code: 'PHOTO_TOO_LARGE', message: 'Photo must be at most 5 MB' });
    const mimeType = detectImageType(file.buffer);
    if (!mimeType) throw new BadRequestException({ code: 'PHOTO_TYPE_NOT_ALLOWED', message: 'Only JPG, PNG, or WebP images are allowed' });
    const data = { mimeType, sizeBytes: file.buffer.length, data: file.buffer };
    const avatar = await this.prisma.db.userAvatar.upsert({
      where: { userId }, create: { userId, ...data }, update: data,
      select: { mimeType: true, sizeBytes: true, updatedAt: true },
    });
    return avatar;
  }

  async getAvatar(userId: string) {
    const avatar = await this.prisma.db.userAvatar.findUnique({ where: { userId } });
    if (!avatar) throw new NotFoundException({ code: 'AVATAR_NOT_FOUND', message: 'No profile photo' });
    return avatar;
  }

  async removeAvatar(userId: string) {
    await this.prisma.db.userAvatar.deleteMany({ where: { userId } });
    return { deleted: true };
  }
}
