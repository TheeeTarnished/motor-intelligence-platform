import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { USAGE_PROFILES } from '../common/usage-profiles';

export const BRAKE_TYPES = ['disc', 'drum'] as const;
export const FUEL_SYSTEMS = ['fi', 'carburetor'] as const;

export class CreateMotorcycleDto {
  @IsString() @MaxLength(100) brand!: string;
  @IsString() @MaxLength(100) model!: string;
  @IsInt() @Min(1885) @Max(new Date().getUTCFullYear() + 1) productionYear!: number;
  @IsOptional() @IsString() @MaxLength(50) category?: string | null;
  @IsOptional() @IsString() @MaxLength(100) variant?: string | null;
  @IsOptional() @IsString() @MaxLength(20) licensePlate?: string | null;
  @IsInt() @Min(0) currentOdometer!: number;
  @IsOptional() @IsString() @MaxLength(50) driveType?: string | null;
  @IsOptional() @IsString() @MaxLength(50) coolingType?: string | null;
  @IsOptional() @IsIn(BRAKE_TYPES) frontBrakeType?: string | null;
  @IsOptional() @IsIn(BRAKE_TYPES) rearBrakeType?: string | null;
  @IsOptional() @IsIn(FUEL_SYSTEMS) fuelSystem?: string | null;
  @IsOptional() @IsIn(USAGE_PROFILES) usageProfile?: string;
}

export class UpdateMotorcycleDto {
  @IsOptional() @IsString() @MaxLength(100) brand?: string;
  @IsOptional() @IsString() @MaxLength(100) model?: string;
  @IsOptional() @IsInt() @Min(1885) @Max(new Date().getUTCFullYear() + 1) productionYear?: number;
  @IsOptional() @IsString() @MaxLength(50) category?: string | null;
  @IsOptional() @IsString() @MaxLength(100) variant?: string | null;
  @IsOptional() @IsString() @MaxLength(20) licensePlate?: string | null;
  @IsOptional() @IsInt() @Min(0) currentOdometer?: number;
  @IsOptional() @IsString() @MaxLength(50) driveType?: string | null;
  @IsOptional() @IsString() @MaxLength(50) coolingType?: string | null;
  @IsOptional() @IsIn(BRAKE_TYPES) frontBrakeType?: string | null;
  @IsOptional() @IsIn(BRAKE_TYPES) rearBrakeType?: string | null;
  @IsOptional() @IsIn(FUEL_SYSTEMS) fuelSystem?: string | null;
  @IsOptional() @IsIn(USAGE_PROFILES) usageProfile?: string;
}

export class OdometerDto {
  @IsInt() @Min(0) odometerValue!: number;
  @IsOptional() @IsString() @MaxLength(500) note?: string;
}

export class ModelSpecsQueryDto {
  @IsString() @MaxLength(100) brand!: string;
  @IsString() @MaxLength(100) model!: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1885) @Max(new Date().getUTCFullYear() + 1) year?: number;
}
