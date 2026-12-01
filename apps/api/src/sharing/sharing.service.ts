import { Injectable, NotFoundException } from '@nestjs/common';
import { createHash, randomBytes } from 'crypto';
import { PrismaService } from '../common/prisma.service';

export const SHARE_EXPIRY_DAYS = [7, 30, 90] as const;
export const DEFAULT_SHARE_EXPIRY_DAYS = 30;
const DAY_MS = 24 * 60 * 60 * 1000;

function hashToken(token: string) {
  return createHash('sha256').update(token).digest('hex');
}

/**
 * Read-only service history for a share link. Deliberately excludes owner identity, licence plate,
 * free-text notes and costs, which may contain personal data.
 */
export function publicServiceHistory(motorcycle: any, records: any[], expiresAt: Date | null) {
  return {
    motorcycle: {
      brand: motorcycle.brand,
      model: motorcycle.model,
      productionYear: motorcycle.productionYear,
      variant: motorcycle.variant ?? null,
      category: motorcycle.category ?? null,
      currentOdometer: motorcycle.currentOdometer,
    },
    records: records.map((record) => ({
      performedAt: record.performedAt,
      type: record.type,
      odometerValue: record.odometerValue ?? null,
      workshopName: record.workshopName ?? null,
      items: (record.items ?? []).map((item: any) => ({ itemName: item.itemName, action: item.action })),
    })),
    expiresAt,
    generatedAt: new Date(),
  };
}

@Injectable()
export class SharingService {
  constructor(private readonly prisma: PrismaService) {}

  async create(ownerId: string, motorcycleId: string, expiresInDays: number = DEFAULT_SHARE_EXPIRY_DAYS) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    const token = randomBytes(32).toString('base64url');
    const link = await this.prisma.db.serviceHistoryShare.create({
      data: { motorcycleId, tokenHash: hashToken(token), expiresAt: new Date(Date.now() + expiresInDays * DAY_MS) },
      select: { id: true, expiresAt: true, createdAt: true },
    });
    // The token is returned only once; only its hash is stored.
    return { ...link, token, path: `/api/v1/public/service-history/${token}` };
  }

  async list(ownerId: string, motorcycleId: string) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    const links = await this.prisma.db.serviceHistoryShare.findMany({
      where: { motorcycleId }, orderBy: { createdAt: 'desc' },
      select: { id: true, expiresAt: true, revokedAt: true, createdAt: true },
    });
    const now = new Date();
    return links.map((link) => ({ ...link, active: !link.revokedAt && link.expiresAt > now }));
  }

  async revoke(ownerId: string, motorcycleId: string, linkId: string) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    const result = await this.prisma.db.serviceHistoryShare.updateMany({
      where: { id: linkId, motorcycleId, revokedAt: null }, data: { revokedAt: new Date() },
    });
    if (result.count !== 1) throw new NotFoundException({ code: 'SHARE_LINK_NOT_FOUND', message: 'Share link not found or already revoked' });
    return { revoked: true };
  }

  /** Owner's own export: same personal-data-free content as the share link. */
  async ownerHistory(ownerId: string, motorcycleId: string) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    const [motorcycle, records] = await Promise.all([
      this.prisma.db.motorcycle.findUnique({ where: { id: motorcycleId } }),
      this.prisma.db.maintenanceRecord.findMany({ where: { motorcycleId }, include: { items: true }, orderBy: { performedAt: 'desc' } }),
    ]);
    return publicServiceHistory(motorcycle, records, null);
  }

  async publicHistory(token: string) {
    const link = await this.prisma.db.serviceHistoryShare.findUnique({ where: { tokenHash: hashToken(token) } });
    if (!link || link.revokedAt || link.expiresAt <= new Date()) {
      throw new NotFoundException({ code: 'SHARE_LINK_INVALID', message: 'This service history link is invalid, expired, or revoked' });
    }
    const [motorcycle, records] = await Promise.all([
      this.prisma.db.motorcycle.findUnique({ where: { id: link.motorcycleId } }),
      this.prisma.db.maintenanceRecord.findMany({
        where: { motorcycleId: link.motorcycleId }, include: { items: true }, orderBy: { performedAt: 'desc' },
      }),
    ]);
    if (!motorcycle) throw new NotFoundException({ code: 'SHARE_LINK_INVALID', message: 'This service history link is invalid, expired, or revoked' });
    return publicServiceHistory(motorcycle, records, link.expiresAt);
  }

  private async assertMotorcycle(ownerId: string, motorcycleId: string) {
    const motorcycle = await this.prisma.db.motorcycle.findFirst({ where: { id: motorcycleId, ownerId }, select: { id: true } });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
  }
}
