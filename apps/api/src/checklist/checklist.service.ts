import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { SubmitWeeklyChecklistDto } from './checklist.dto';
import {
  WEEKLY_CHECKLIST_KIND, WEEKLY_CHECKLIST_PERIOD_DAYS, WEEKLY_REMINDER_TITLE, weeklyChecklistFor,
} from './weekly-checklist';

const PERIOD_MS = WEEKLY_CHECKLIST_PERIOD_DAYS * 24 * 60 * 60 * 1000;

@Injectable()
export class ChecklistService {
  constructor(private readonly prisma: PrismaService) {}

  async weekly(ownerId: string, motorcycleId: string) {
    const motorcycle = await this.motorcycle(ownerId, motorcycleId);
    const last = await this.lastChecklist(motorcycleId);
    const periodStart = last?.inspectedAt ?? motorcycle.createdAt;
    const nextDueAt = new Date(periodStart.getTime() + PERIOD_MS);
    return {
      items: weeklyChecklistFor(motorcycle),
      lastCompletedAt: last?.inspectedAt ?? null,
      lastResult: last ?? null,
      nextDueAt,
      isDue: nextDueAt <= new Date(),
    };
  }

  async submitWeekly(ownerId: string, motorcycleId: string, dto: SubmitWeeklyChecklistDto) {
    const motorcycle = await this.motorcycle(ownerId, motorcycleId);
    const template = weeklyChecklistFor(motorcycle);
    const byCode = new Map(template.map((item) => [item.code, item]));
    const seen = new Set<string>();
    for (const answer of dto.items) {
      if (!byCode.has(answer.code)) throw new BadRequestException({ code: 'CHECKLIST_ITEM_NOT_APPLICABLE', message: `Checklist item ${answer.code} is not applicable to this motorcycle` });
      if (seen.has(answer.code)) throw new BadRequestException({ code: 'CHECKLIST_ITEM_DUPLICATE', message: `Checklist item ${answer.code} was submitted twice` });
      seen.add(answer.code);
    }
    if (dto.odometerValue !== undefined && motorcycle.currentOdometer != null && dto.odometerValue > motorcycle.currentOdometer) {
      throw new BadRequestException({ code: 'ODOMETER_EXCEEDS_CURRENT', message: 'Record an odometer log before creating a record above the current odometer' });
    }
    const codes = template.map((item) => item.componentCode).filter((code): code is string => !!code);
    const components = await this.prisma.db.component.findMany({ where: { code: { in: codes } }, select: { id: true, code: true } });
    const componentIdByCode = new Map(components.map((component) => [component.code, component.id]));
    return this.prisma.db.inspection.create({
      data: {
        motorcycleId,
        kind: WEEKLY_CHECKLIST_KIND,
        inspectedAt: new Date(),
        odometerValue: dto.odometerValue,
        notes: dto.notes,
        items: { create: dto.items.map((answer) => {
          const item = byCode.get(answer.code)!;
          return {
            itemName: item.label,
            result: answer.result,
            notes: answer.notes,
            componentId: item.componentCode ? componentIdByCode.get(item.componentCode) ?? null : null,
          };
        }) },
      },
      include: { items: true },
    });
  }

  /** In-app reminder only: one unread reminder per motorcycle per overdue weekly period. */
  async ensureWeeklyReminders(userId: string) {
    const motorcycles = await this.prisma.db.motorcycle.findMany({ where: { ownerId: userId }, select: { id: true, brand: true, model: true, createdAt: true } });
    const now = new Date();
    for (const motorcycle of motorcycles) {
      const last = await this.lastChecklist(motorcycle.id);
      const periodStart = last?.inspectedAt ?? motorcycle.createdAt;
      if (periodStart.getTime() + PERIOD_MS > now.getTime()) continue;
      const existing = await this.prisma.db.notification.findFirst({
        where: { userId, motorcycleId: motorcycle.id, title: WEEKLY_REMINDER_TITLE, createdAt: { gte: periodStart } },
        select: { id: true },
      });
      if (existing) continue;
      await this.prisma.db.notification.create({ data: {
        userId, motorcycleId: motorcycle.id, title: WEEKLY_REMINDER_TITLE, status: 'unread',
        body: `Lakukan pemeriksaan rutin (ban, lampu, rem, oli) untuk ${motorcycle.brand} ${motorcycle.model}.`,
      } });
    }
  }

  private lastChecklist(motorcycleId: string) {
    return this.prisma.db.inspection.findFirst({
      where: { motorcycleId, kind: WEEKLY_CHECKLIST_KIND }, orderBy: { inspectedAt: 'desc' }, include: { items: true },
    });
  }

  private async motorcycle(ownerId: string, id: string) {
    const motorcycle = await this.prisma.db.motorcycle.findFirst({ where: { id, ownerId } });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
    return motorcycle;
  }
}
