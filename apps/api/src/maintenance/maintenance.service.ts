import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { CreateInspectionDto, CreateMaintenanceRecordDto } from './maintenance.dto';

export interface CostRecord { performedAt: Date; cost: unknown; type: string }

function monthKey(date: Date) { return date.toISOString().slice(0, 7); }

/**
 * Totals per month/year from the owner's own records. The estimate is the plain average per month
 * over the months covered by that history; no outside price data is used.
 */
export function summarizeCosts(records: CostRecord[], now = new Date()) {
  const priced = records
    .map((record) => ({ ...record, amount: record.cost == null ? null : Number(record.cost) }))
    .filter((record): record is CostRecord & { amount: number } => record.amount != null && Number.isFinite(record.amount));
  const byMonth = new Map<string, number>();
  const byYear = new Map<string, number>();
  const byType = new Map<string, number>();
  let total = 0;
  for (const record of priced) {
    total += record.amount;
    byMonth.set(monthKey(record.performedAt), (byMonth.get(monthKey(record.performedAt)) ?? 0) + record.amount);
    const year = String(record.performedAt.getUTCFullYear());
    byYear.set(year, (byYear.get(year) ?? 0) + record.amount);
    byType.set(record.type, (byType.get(record.type) ?? 0) + record.amount);
  }
  const round = (value: number) => Math.round(value * 100) / 100;
  const toList = (map: Map<string, number>, key: string) => [...map.entries()].sort(([a], [b]) => b.localeCompare(a)).map(([k, v]) => ({ [key]: k, total: round(v) }));
  let estimate: { averagePerMonth: number; monthsCovered: number; basis: string } | null = null;
  if (priced.length) {
    const first = priced.reduce((min, record) => (record.performedAt < min ? record.performedAt : min), priced[0].performedAt);
    const monthsCovered = Math.max(1, (now.getUTCFullYear() - first.getUTCFullYear()) * 12 + now.getUTCMonth() - first.getUTCMonth() + 1);
    estimate = { averagePerMonth: round(total / monthsCovered), monthsCovered, basis: 'own_history_average' };
  }
  return {
    currency: 'IDR',
    total: round(total),
    recordCount: records.length,
    pricedRecordCount: priced.length,
    byMonth: toList(byMonth, 'month'),
    byYear: toList(byYear, 'year'),
    byType: toList(byType, 'type'),
    estimate,
  };
}

@Injectable()
export class MaintenanceService {
  constructor(private readonly prisma: PrismaService) {}

  async listRecords(ownerId: string, motorcycleId: string) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    return this.prisma.db.maintenanceRecord.findMany({ where: { motorcycleId }, include: { items: true, _count: { select: { photos: true } } }, orderBy: { performedAt: 'desc' } });
  }

  async createRecord(ownerId: string, motorcycleId: string, dto: CreateMaintenanceRecordDto) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    await this.checkOdometer(motorcycleId, dto.odometerValue);
    return this.prisma.db.maintenanceRecord.create({
      data: {
        motorcycleId, performedAt: new Date(dto.performedAt), odometerValue: dto.odometerValue,
        workshopName: dto.workshopName, cost: dto.cost, notes: dto.notes, type: dto.type,
        items: { create: dto.items.map((item) => ({ ...item })) },
      }, include: { items: true },
    });
  }

  async costSummary(ownerId: string, motorcycleId: string) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    const records = await this.prisma.db.maintenanceRecord.findMany({
      where: { motorcycleId }, select: { performedAt: true, cost: true, type: true },
    });
    return summarizeCosts(records);
  }

  async listInspections(ownerId: string, motorcycleId: string) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    return this.prisma.db.inspection.findMany({ where: { motorcycleId }, include: { items: true }, orderBy: { inspectedAt: 'desc' } });
  }

  async createInspection(ownerId: string, motorcycleId: string, dto: CreateInspectionDto) {
    await this.assertMotorcycle(ownerId, motorcycleId);
    await this.checkOdometer(motorcycleId, dto.odometerValue);
    return this.prisma.db.inspection.create({
      data: {
        motorcycleId, inspectedAt: new Date(dto.inspectedAt), odometerValue: dto.odometerValue, notes: dto.notes,
        items: { create: dto.items.map((item) => ({ ...item })) },
      }, include: { items: true },
    });
  }

  private async assertMotorcycle(ownerId: string, motorcycleId: string) {
    const motorcycle = await this.prisma.db.motorcycle.findFirst({ where: { id: motorcycleId, ownerId }, select: { id: true } });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
  }

  private async checkOdometer(motorcycleId: string, value?: number) {
    if (value === undefined) return;
    const motorcycle = await this.prisma.db.motorcycle.findUnique({ where: { id: motorcycleId }, select: { currentOdometer: true } });
    if (motorcycle?.currentOdometer != null && value > motorcycle.currentOdometer) {
      throw new BadRequestException({ code: 'ODOMETER_EXCEEDS_CURRENT', message: 'Record an odometer log before creating a record above the current odometer' });
    }
  }
}
