import { Controller, Get, Param, ParseUUIDPipe, UseGuards } from '@nestjs/common';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { ScheduleService } from './schedule.service';

@Controller('motorcycles/:motorcycleId/schedules')
@UseGuards(JwtAuthGuard)
export class ScheduleController {
  constructor(private readonly schedules: ScheduleService) {}
  @Get() list(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) motorcycleId: string) {
    return this.schedules.listForMotorcycle(user.id, motorcycleId);
  }
}
