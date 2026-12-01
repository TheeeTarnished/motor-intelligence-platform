import { Injectable, NotFoundException } from '@nestjs/common';
import { ChecklistService } from '../checklist/checklist.service';
import { PrismaService } from '../common/prisma.service';

@Injectable()
export class NotificationsService {
  constructor(private readonly prisma: PrismaService, private readonly checklist: ChecklistService) {}

  async list(userId: string) {
    await this.checklist.ensureWeeklyReminders(userId);
    return this.prisma.db.notification.findMany({ where: { userId }, orderBy: { createdAt: 'desc' } });
  }

  async markRead(userId: string, id: string) {
    const result = await this.prisma.db.notification.updateMany({ where: { id, userId }, data: { status: 'read', readAt: new Date() } });
    if (result.count !== 1) throw new NotFoundException({ code: 'NOTIFICATION_NOT_FOUND', message: 'Notification not found' });
    return this.prisma.db.notification.findUnique({ where: { id } });
  }
}
