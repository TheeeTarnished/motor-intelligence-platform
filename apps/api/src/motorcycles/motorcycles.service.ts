import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { CreateMotorcycleDto, OdometerDto, UpdateMotorcycleDto } from './motorcycles.dto';

const motorcycleSelect = {
  id: true, ownerId: true, brand: true, model: true, productionYear: true, category: true, variant: true,
  licensePlate: true, currentOdometer: true, driveType: true, coolingType: true,
  frontBrakeType: true, rearBrakeType: true, usageProfile: true, createdAt: true, updatedAt: true,
};

@Injectable()
export class MotorcyclesService {
  constructor(private readonly prisma: PrismaService) {}

  list(ownerId: string) { return this.prisma.db.motorcycle.findMany({ where: { ownerId }, select: motorcycleSelect, orderBy: { createdAt: 'desc' } }); }

  /** Cooling type stated by the maintenance data source for this exact model, when the user did not give one. */
  private async sourcedCoolingType(brand?: string | null, model?: string | null): Promise<string | null> {
    if (!brand || !model) return null;
    const found = await this.prisma.db.maintenanceSourceModel.findFirst({
      where: { isActive: true, brand: { equals: brand.trim(), mode: 'insensitive' }, model: { equals: model.trim(), mode: 'insensitive' }, coolingType: { not: null } },
      select: { coolingType: true },
    });
    return found?.coolingType ?? null;
  }

  async create(ownerId: string, dto: CreateMotorcycleDto) {
    const coolingType = dto.coolingType ?? await this.sourcedCoolingType(dto.brand, dto.model);
    return this.prisma.db.motorcycle.create({ data: { ...dto, coolingType, ownerId }, select: motorcycleSelect });
  }

  async get(ownerId: string, id: string) {
    const motorcycle = await this.prisma.db.motorcycle.findFirst({ where: { id, ownerId }, select: motorcycleSelect });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
    return motorcycle;
  }

  async update(ownerId: string, id: string, dto: UpdateMotorcycleDto) {
    const existing = await this.get(ownerId, id);
    if (dto.currentOdometer !== undefined) {
      const current = await this.prisma.db.motorcycle.findUnique({ where: { id }, select: { currentOdometer: true } });
      if (current?.currentOdometer != null && dto.currentOdometer < current.currentOdometer) {
        throw new BadRequestException({ code: 'ODOMETER_CANNOT_DECREASE', message: 'Odometer cannot be decreased' });
      }
    }
    // A changed model takes the cooling type its data source states, unless the user sets one explicitly.
    const modelChanged = (dto.brand !== undefined && dto.brand !== existing.brand) || (dto.model !== undefined && dto.model !== existing.model);
    const data = dto.coolingType === undefined && modelChanged
      ? { ...dto, coolingType: await this.sourcedCoolingType(dto.brand ?? existing.brand, dto.model ?? existing.model) }
      : dto;
    return this.prisma.db.motorcycle.update({ where: { id }, data, select: motorcycleSelect });
  }

  async remove(ownerId: string, id: string) {
    await this.get(ownerId, id);
    await this.prisma.db.motorcycle.delete({ where: { id } });
    return { deleted: true };
  }

  async recordOdometer(ownerId: string, id: string, dto: OdometerDto) {
    await this.get(ownerId, id);
    return this.prisma.db.$transaction(async (tx) => {
      const current = await tx.motorcycle.findUnique({ where: { id }, select: { currentOdometer: true } });
      if (current?.currentOdometer != null && dto.odometerValue < current.currentOdometer) {
        throw new BadRequestException({ code: 'ODOMETER_CANNOT_DECREASE', message: 'Odometer cannot be decreased' });
      }
      const recordedAt = new Date();
      const log = await tx.odometerLog.create({ data: { motorcycleId: id, odometerValue: dto.odometerValue, recordedAt, note: dto.note } });
      await tx.motorcycle.update({ where: { id }, data: { currentOdometer: dto.odometerValue } });
      return log;
    });
  }
}
