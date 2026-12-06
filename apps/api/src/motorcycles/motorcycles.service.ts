import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { CreateMotorcycleDto, OdometerDto, UpdateMotorcycleDto } from './motorcycles.dto';
import { resolveModelSpecs, withModelSpecs } from './model-specs';

const motorcycleSelect = {
  id: true, ownerId: true, brand: true, model: true, productionYear: true, category: true, variant: true,
  licensePlate: true, currentOdometer: true, driveType: true, coolingType: true,
  frontBrakeType: true, rearBrakeType: true, fuelSystem: true, usageProfile: true, createdAt: true, updatedAt: true,
};

@Injectable()
export class MotorcyclesService {
  constructor(private readonly prisma: PrismaService) {}

  list(ownerId: string) { return this.prisma.db.motorcycle.findMany({ where: { ownerId }, select: motorcycleSelect, orderBy: { createdAt: 'desc' } }); }

  /** Facts the maintenance source states for this model (cooling type, fuel system), if any. */
  private async sourcedFacts(brand?: string | null, model?: string | null): Promise<{ coolingType: string | null; fuelSystem: string | null }> {
    if (!brand || !model) return { coolingType: null, fuelSystem: null };
    const found = await this.prisma.db.maintenanceSourceModel.findMany({
      where: { isActive: true, brand: { equals: brand.trim(), mode: 'insensitive' }, model: { equals: model.trim(), mode: 'insensitive' } },
      select: { coolingType: true, fuelSystem: true },
    });
    return {
      coolingType: found.find((m: any) => m.coolingType)?.coolingType ?? null,
      fuelSystem: found.find((m: any) => m.fuelSystem)?.fuelSystem ?? null,
    };
  }

  async create(ownerId: string, dto: CreateMotorcycleDto) {
    const sourced = await this.sourcedFacts(dto.brand, dto.model);
    const specs = resolveModelSpecs(dto.brand, dto.model, dto.productionYear);
    // Fuel system and brakes fixed for this model and year override what the client sent.
    const data = withModelSpecs({
      ...dto,
      coolingType: dto.coolingType ?? sourced.coolingType,
      fuelSystem: dto.fuelSystem ?? (specs.covered ? null : sourced.fuelSystem),
    }, specs);
    return this.prisma.db.motorcycle.create({ data: { ...data, ownerId }, select: motorcycleSelect });
  }

  /** Fuel system and brake types fixed for a model and year; null facts are the user's choice. */
  specs(brand?: string, model?: string, year?: number) { return resolveModelSpecs(brand, model, year); }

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
    // A changed model takes the facts its data source states, unless the user sets them explicitly.
    const modelChanged = (dto.brand !== undefined && dto.brand !== existing.brand) || (dto.model !== undefined && dto.model !== existing.model);
    let data: UpdateMotorcycleDto = { ...dto };
    const brand = dto.brand ?? existing.brand;
    const model = dto.model ?? existing.model;
    const specs = resolveModelSpecs(brand, model, dto.productionYear ?? existing.productionYear);
    if (modelChanged) {
      const sourced = await this.sourcedFacts(brand, model);
      if (dto.coolingType === undefined) data.coolingType = sourced.coolingType;
      if (dto.fuelSystem === undefined) data.fuelSystem = specs.covered ? null : sourced.fuelSystem;
    }
    // Fuel system and brakes fixed for this model and year always win over the client's values.
    data = withModelSpecs(data, specs);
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
