import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { CreateMotorcycleDto, OdometerDto, UpdateMotorcycleDto } from './motorcycles.dto';
import { resolveModelSpecs, withModelSpecs } from './model-specs';
import { odometerCorrectionFloor } from '../trips/trip-math';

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
    let resetCarry = false;
    if (dto.currentOdometer !== undefined) {
      resetCarry = await this.checkReading(this.prisma.db, id, dto.currentOdometer);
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
    return this.prisma.db.motorcycle.update({ where: { id }, data: { ...data, ...(resetCarry ? { tripMetersCarry: 0 } : {}) }, select: motorcycleSelect });
  }

  async remove(ownerId: string, id: string) {
    await this.get(ownerId, id);
    await this.prisma.db.motorcycle.delete({ where: { id } });
    return { deleted: true };
  }

  async recordOdometer(ownerId: string, id: string, dto: OdometerDto) {
    await this.get(ownerId, id);
    return this.prisma.db.$transaction(async (tx) => {
      const resetCarry = await this.checkReading(tx, id, dto.odometerValue);
      const recordedAt = new Date();
      const log = await tx.odometerLog.create({ data: { motorcycleId: id, odometerValue: dto.odometerValue, recordedAt, note: dto.note, source: 'manual' } });
      await tx.motorcycle.update({ where: { id }, data: { currentOdometer: dto.odometerValue, ...(resetCarry ? { tripMetersCarry: 0 } : {}) } });
      return log;
    });
  }

  /**
   * A speedometer reading may go up freely. It may go down only to take back km that GPS trips
   * added since the last manual reading (the speedometer wins over GPS), never below a saved
   * service or inspection. Returns true when the reading corrects GPS km (carried metres reset).
   */
  private async checkReading(db: any, id: string, value: number): Promise<boolean> {
    const motor = await db.motorcycle.findUnique({ where: { id }, select: { currentOdometer: true } });
    if (motor?.currentOdometer == null || value >= motor.currentOdometer) return false;
    const lastManual = await db.odometerLog.findFirst({ where: { motorcycleId: id, source: 'manual' }, orderBy: { createdAt: 'desc' }, select: { createdAt: true } });
    const trips = await db.trip.aggregate({
      where: { motorcycleId: id, status: 'assigned', ...(lastManual ? { assignedAt: { gt: lastManual.createdAt } } : {}) },
      _sum: { kmAdded: true },
    });
    const [record, inspection] = await Promise.all([
      db.maintenanceRecord.aggregate({ where: { motorcycleId: id }, _max: { odometerValue: true } }),
      db.inspection.aggregate({ where: { motorcycleId: id }, _max: { odometerValue: true } }),
    ]);
    const highest = Math.max(record._max.odometerValue ?? 0, inspection._max.odometerValue ?? 0);
    const floor = odometerCorrectionFloor(motor.currentOdometer, trips._sum.kmAdded ?? 0, highest);
    if (value < floor) {
      throw new BadRequestException({ code: 'ODOMETER_CANNOT_DECREASE', message: `Odometer cannot be decreased below ${floor} km` });
    }
    return true;
  }
}
