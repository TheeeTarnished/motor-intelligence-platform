import { IsBoolean } from 'class-validator';

export class ReadNotificationDto {
  @IsBoolean() read!: boolean;
}
