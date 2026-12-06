import { Controller, Get, Param, ParseUUIDPipe, UseGuards } from '@nestjs/common';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { ComponentStatusService } from './component-status.service';

@Controller('motorcycles/:motorcycleId/components')
@UseGuards(JwtAuthGuard)
export class ComponentStatusController {
  constructor(private readonly status: ComponentStatusService) {}

  @Get('status') list(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) motorcycleId: string) {
    return this.status.list(user.id, motorcycleId);
  }

  @Get(':componentId/history') history(
    @CurrentUser() user: AuthenticatedUser,
    @Param('motorcycleId', ParseUUIDPipe) motorcycleId: string,
    @Param('componentId', ParseUUIDPipe) componentId: string,
  ) {
    return this.status.history(user.id, motorcycleId, componentId);
  }
}
