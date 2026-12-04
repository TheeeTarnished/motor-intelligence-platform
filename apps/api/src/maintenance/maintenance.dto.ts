import { IsArray, IsDateString, IsIn, IsInt, IsNumber, IsOptional, IsString, IsUUID, MaxLength, Min, ValidateNested } from 'class-validator';
import { MAINTENANCE_TASKS } from '../importer/category-rules';
import { Type } from 'class-transformer';

export class MaintenanceItemDto {
  @IsOptional() @IsUUID() componentId?: string;
  /** inspect | clean | adjust | replace | service: which sourced task this item fulfils. */
  @IsOptional() @IsIn(MAINTENANCE_TASKS) task?: string;
  @IsString() @MaxLength(150) itemName!: string;
  @IsString() @MaxLength(100) action!: string;
  @IsOptional() @IsString() @MaxLength(1000) notes?: string;
}

export class CreateMaintenanceRecordDto {
  @IsDateString() performedAt!: string;
  @IsOptional() @IsInt() @Min(0) odometerValue?: number;
  @IsOptional() @IsString() @MaxLength(150) workshopName?: string;
  @IsOptional() @IsNumber() @Min(0) cost?: number;
  @IsOptional() @IsString() @MaxLength(2000) notes?: string;
  @IsString() @MaxLength(50) type!: string;
  @IsArray() @ValidateNested({ each: true }) @Type(() => MaintenanceItemDto) items!: MaintenanceItemDto[];
}

export class InspectionItemDto {
  @IsOptional() @IsString() componentId?: string;
  @IsString() @MaxLength(150) itemName!: string;
  @IsString() @MaxLength(50) result!: string;
  @IsOptional() @IsString() @MaxLength(1000) notes?: string;
}

export class CreateInspectionDto {
  @IsDateString() inspectedAt!: string;
  @IsOptional() @IsInt() @Min(0) odometerValue?: number;
  @IsOptional() @IsString() @MaxLength(2000) notes?: string;
  @IsArray() @ValidateNested({ each: true }) @Type(() => InspectionItemDto) items!: InspectionItemDto[];
}
