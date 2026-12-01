import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { UpdateMeDto } from './users.dto';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async me(userId: string) {
    const user = await this.prisma.db.user.findUnique({
      where: { id: userId },
      select: { id: true, name: true, email: true, phone: true, role: true, isActive: true, createdAt: true, updatedAt: true },
    });
    if (!user) throw new NotFoundException();
    return user;
  }

  async update(userId: string, dto: UpdateMeDto) {
    if (dto.email) {
      const email = dto.email.trim().toLowerCase();
      const existing = await this.prisma.db.user.findUnique({ where: { email } });
      if (existing && existing.id !== userId) throw new ConflictException({ code: 'EMAIL_IN_USE', message: 'Email is already registered' });
      dto.email = email;
    }
    return this.prisma.db.user.update({
      where: { id: userId },
      data: { ...dto, name: dto.name?.trim() },
      select: { id: true, name: true, email: true, phone: true, role: true, isActive: true, createdAt: true, updatedAt: true },
    });
  }
}
