import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { AssignTripDto, CreateTripDto, RidingPatternQueryDto, TripsQueryDto } from './trips.dto';
import { PATTERN_DAYS, addTripDistance, averageSpeedKmh, canRevertTrip, flagReasonFor, ridingPattern, ridingSeconds, trafficLevel } from './trip-math';

const tripSelect = {
  id: true, motorcycleId: true, clientTripId: true, status: true, source: true, startedAt: true, endedAt: true,
  distanceMeters: true, durationSeconds: true, restSeconds: true, journeyId: true, avgSpeedKmh: true, maxSpeedKmh: true, flagged: true, flagReason: true,
  slowSeconds: true, stopCount: true, stopoverSeconds: true, climbMeters: true, descentMeters: true, uphillMeters: true, downhillMeters: true,
  kmAdded: true, assignedAt: true, createdAt: true,
};

/** Adds what is derived from the stored numbers: riding time and macet / padat / lancar. */
function present<T extends { durationSeconds: number; restSeconds: number; stopoverSeconds: number | null; slowSeconds: number | null; distanceMeters: number }>(trip: T) {
  return { ...trip, ridingSeconds: ridingSeconds(trip), traffic: trafficLevel(trip) };
}

/** Allowed clock skew between phone and server. */
const FUTURE_TOLERANCE_MS = 5 * 60_000;

@Injectable()
export class TripsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(ownerId: string, q: TripsQueryDto) {
    const trips = await this.prisma.db.trip.findMany({
      where: { ownerId, ...(q.motorcycleId ? { motorcycleId: q.motorcycleId } : {}), ...(q.status ? { status: q.status } : {}) },
      select: tripSelect,
      orderBy: { startedAt: 'desc' },
      take: q.limit ?? 100,
    });
    return trips.map(present);
  }

  /** Traffic and slopes of one motorcycle over the last 30 days, and whether to suggest "Sering macet". */
  async pattern(ownerId: string, q: RidingPatternQueryDto) {
    const motor = await this.prisma.db.motorcycle.findFirst({ where: { id: q.motorcycleId, ownerId }, select: { usageProfile: true } });
    if (!motor) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
    const since = new Date(Date.now() - PATTERN_DAYS * 86_400_000);
    const trips = await this.prisma.db.trip.findMany({
      where: { ownerId, motorcycleId: q.motorcycleId, status: 'assigned', startedAt: { gte: since } },
      select: tripSelect,
    });
    return { usageProfile: motor.usageProfile, ...ridingPattern(trips, motor.usageProfile) };
  }

  /** Saves a trip summary. Idempotent on clientTripId: a retried upload returns the trip already saved. */
  async create(ownerId: string, dto: CreateTripDto) {
    const existing = await this.prisma.db.trip.findUnique({ where: { ownerId_clientTripId: { ownerId, clientTripId: dto.clientTripId } }, select: tripSelect });
    if (existing) return present(existing);

    const startedAt = new Date(dto.startedAt);
    const endedAt = new Date(dto.endedAt);
    if (!(endedAt > startedAt)) throw new BadRequestException({ code: 'TRIP_INVALID_TIME', message: 'Trip must end after it starts' });
    if (endedAt.getTime() > Date.now() + FUTURE_TOLERANCE_MS) throw new BadRequestException({ code: 'TRIP_IN_FUTURE', message: 'Trip cannot end in the future' });
    const durationSeconds = Math.round((endedAt.getTime() - startedAt.getTime()) / 1000);
    if (durationSeconds > 2 * 86_400) throw new BadRequestException({ code: 'TRIP_TOO_LONG', message: 'Trip cannot last more than 48 hours' });
    if (dto.motorcycleId && dto.notMine) throw new BadRequestException({ code: 'TRIP_ANSWER_CONFLICT', message: 'Choose a motorcycle or "not mine", not both' });

    const restSeconds = dto.restSeconds ?? 0;
    const stopoverSeconds = dto.stopoverSeconds ?? null;
    if (restSeconds + (stopoverSeconds ?? 0) >= durationSeconds) {
      throw new BadRequestException({ code: 'TRIP_INVALID_REST', message: 'Rest and roadside stops must be shorter than the trip' });
    }
    // Riding average: rest and roadside stops are not riding time.
    const avgSpeedKmh = averageSpeedKmh(dto.distanceMeters, durationSeconds, restSeconds + (stopoverSeconds ?? 0));
    const riding = durationSeconds - restSeconds - (stopoverSeconds ?? 0);
    const slowSeconds = dto.slowSeconds == null ? null : Math.min(dto.slowSeconds, riding);
    const flagReason = flagReasonFor(avgSpeedKmh, dto.flagged === true, dto.flagReason);
    const trip = await this.prisma.db.trip.create({
      data: {
        ownerId, clientTripId: dto.clientTripId, source: dto.source, startedAt, endedAt, durationSeconds, restSeconds, journeyId: dto.journeyId ?? null,
        distanceMeters: dto.distanceMeters, avgSpeedKmh, maxSpeedKmh: Math.round(dto.maxSpeedKmh * 10) / 10,
        slowSeconds, stopCount: dto.slowSeconds == null ? null : dto.stopCount ?? 0, stopoverSeconds: dto.slowSeconds == null ? null : stopoverSeconds ?? 0,
        climbMeters: dto.climbMeters ?? null, descentMeters: dto.descentMeters ?? null,
        uphillMeters: dto.uphillMeters ?? null, downhillMeters: dto.downhillMeters ?? null,
        flagged: flagReason != null, flagReason,
        status: dto.notMine ? 'not_mine' : 'unassigned',
      },
      select: tripSelect,
    });
    if (dto.motorcycleId) return this.assign(ownerId, trip.id, { motorcycleId: dto.motorcycleId });
    return present(trip);
  }

  /** "Tadi pakai motor apa?": adds the km to the chosen motorcycle's odometer, or marks the trip as not mine. */
  async assign(ownerId: string, id: string, dto: AssignTripDto) {
    const trip = await this.find(ownerId, id);
    if (trip.status === 'assigned') throw new ConflictException({ code: 'TRIP_ALREADY_ASSIGNED', message: 'Trip already counted on a motorcycle; delete it to undo' });
    if (dto.motorcycleId == null) {
      return present(await this.prisma.db.trip.update({ where: { id }, data: { status: 'not_mine', motorcycleId: null, assignedAt: new Date() }, select: tripSelect }));
    }
    const motorcycleId = dto.motorcycleId;
    const owned = await this.prisma.db.motorcycle.findFirst({ where: { id: motorcycleId, ownerId }, select: { id: true } });
    if (!owned) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });

    const assigned = await this.prisma.db.$transaction(async (tx: any) => {
      // Re-read inside the transaction so two answers at once cannot both add km.
      const fresh = await tx.trip.findUnique({ where: { id }, select: { status: true, distanceMeters: true } });
      if (fresh.status === 'assigned') throw new ConflictException({ code: 'TRIP_ALREADY_ASSIGNED', message: 'Trip already counted on a motorcycle; delete it to undo' });
      const motor = await tx.motorcycle.findUnique({ where: { id: motorcycleId }, select: { currentOdometer: true, tripMetersCarry: true } });
      const { kmAdded, carryAfter } = addTripDistance(motor.tripMetersCarry, fresh.distanceMeters);
      const odometerAfter = motor.currentOdometer + kmAdded;
      let odometerLogId: string | null = null;
      if (kmAdded > 0) {
        const log = await tx.odometerLog.create({
          data: { motorcycleId, odometerValue: odometerAfter, recordedAt: new Date(), note: 'Perjalanan GPS', source: 'trip' },
        });
        odometerLogId = log.id;
      }
      await tx.motorcycle.update({ where: { id: motorcycleId }, data: { currentOdometer: odometerAfter, tripMetersCarry: carryAfter } });
      return tx.trip.update({
        where: { id },
        data: {
          status: 'assigned', motorcycleId, assignedAt: new Date(), kmAdded, odometerLogId,
          odometerBefore: motor.currentOdometer, odometerAfter, carryBefore: motor.tripMetersCarry, carryAfter,
        },
        select: tripSelect,
      });
    });
    return present(assigned);
  }

  /** Deletes a trip. Its km come off the odometer only if nothing changed the odometer since. */
  async remove(ownerId: string, id: string) {
    const trip = await this.find(ownerId, id);
    return this.prisma.db.$transaction(async (tx: any) => {
      let odometerReverted = false;
      if (trip.status === 'assigned' && trip.motorcycleId) {
        const motor = await tx.motorcycle.findUnique({ where: { id: trip.motorcycleId }, select: { currentOdometer: true, tripMetersCarry: true } });
        if (motor && canRevertTrip(trip, motor)) {
          await tx.motorcycle.update({ where: { id: trip.motorcycleId }, data: { currentOdometer: trip.odometerBefore, tripMetersCarry: trip.carryBefore ?? 0 } });
          if (trip.odometerLogId) await tx.odometerLog.deleteMany({ where: { id: trip.odometerLogId } });
          odometerReverted = true;
        }
      }
      await tx.trip.delete({ where: { id } });
      return { deleted: true, odometerReverted, kmRemoved: odometerReverted ? trip.kmAdded ?? 0 : 0 };
    });
  }

  private async find(ownerId: string, id: string) {
    const trip = await this.prisma.db.trip.findFirst({ where: { id, ownerId } });
    if (!trip) throw new NotFoundException({ code: 'TRIP_NOT_FOUND', message: 'Trip not found' });
    return trip;
  }
}
