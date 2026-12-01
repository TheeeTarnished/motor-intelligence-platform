import { Type } from 'class-transformer';
import { ArrayMinSize, IsArray, IsIn, IsInt, IsOptional, IsString, MaxLength, Min, ValidateNested } from 'class-validator';
import { CHECKLIST_RESULTS } from './weekly-checklist';

export class WeeklyChecklistAnswerDto {
  @IsString() @MaxLength(50) code!: string;
  @IsIn(CHECKLIST_RESULTS) result!: string;
  @IsOptional() @IsString() @MaxLength(1000) notes?: string;
}

export class SubmitWeeklyChecklistDto {
  @IsOptional() @IsInt() @Min(0) odometerValue?: number;
  @IsOptional() @IsString() @MaxLength(2000) notes?: string;
  @IsArray() @ArrayMinSize(1) @ValidateNested({ each: true }) @Type(() => WeeklyChecklistAnswerDto) items!: WeeklyChecklistAnswerDto[];
}
