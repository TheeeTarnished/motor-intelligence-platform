import { IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';

export class StartDiagnosticDto {
  @IsUUID() motorcycleId!: string;
  @IsUUID() componentId!: string;
}

export class AnswerDiagnosticDto {
  @IsUUID() questionId!: string;
  @IsOptional() @IsString() @MaxLength(4000) answerValue?: string;
  @IsOptional() @IsString() @MaxLength(4000) answerText?: string;
}
