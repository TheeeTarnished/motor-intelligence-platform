import { Type } from 'class-transformer';
import { IsBoolean, IsDateString, IsIn, IsInt, IsNumber, IsOptional, IsString, IsUUID, Matches, Max, MaxLength, Min, ValidateIf } from 'class-validator';

export const TRIP_SOURCES = ['auto', 'manual'] as const;
export const TRIP_STATUSES = ['unassigned', 'assigned', 'not_mine'] as const;

/** Summary of one trip. The route (GPS points) is never sent. */
export class CreateTripDto {
  @IsString() @Matches(/^[A-Za-z0-9_-]{8,64}$/) clientTripId!: string;
  @IsIn(TRIP_SOURCES) source!: string;
  @IsDateString() startedAt!: string;
  @IsDateString() endedAt!: string;
  /** Up to 2000 km in one trip. */
  @IsInt() @Min(0) @Max(2_000_000) distanceMeters!: number;
  @IsNumber() @Min(0) @Max(400) maxSpeedKmh!: number;
  /** Time stopped in rest mode during this trip. */
  @IsOptional() @IsInt() @Min(0) @Max(172_800) restSeconds?: number;
  /** Segments of one ride (split by long stops) share this id. */
  @IsOptional() @IsString() @Matches(/^[A-Za-z0-9_-]{8,64}$/) journeyId?: string;
  @IsOptional() @IsBoolean() flagged?: boolean;
  @IsOptional() @IsString() @MaxLength(200) flagReason?: string;
  /** Answer already given on the phone; omitted = ask later ("belum dipilih"). */
  @IsOptional() @IsUUID() motorcycleId?: string;
  @IsOptional() @IsBoolean() notMine?: boolean;
}

/** "Tadi pakai motor apa?": a motorcycle id, or null for "Bukan motor saya". */
export class AssignTripDto {
  @ValidateIf((_, value) => value !== null) @IsUUID() motorcycleId!: string | null;
}

export class TripsQueryDto {
  @IsOptional() @IsUUID() motorcycleId?: string;
  @IsOptional() @IsIn(TRIP_STATUSES) status?: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(200) limit?: number;
}
