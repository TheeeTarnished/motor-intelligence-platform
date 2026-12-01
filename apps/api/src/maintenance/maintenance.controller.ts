import { Body, Controller, Get, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { CreateInspectionDto, CreateMaintenanceRecordDto } from './maintenance.dto';
import { MaintenanceService } from './maintenance.service';

@Controller('motorcycles/:motorcycleId')
@UseGuards(JwtAuthGuard)
export class MaintenanceController {
  constructor(private readonly maintenance: MaintenanceService) {}

  @Get('maintenance-records') records(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string) { return this.maintenance.listRecords(user.id, id); }
  @Post('maintenance-records') createRecord(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string, @Body() dto: CreateMaintenanceRecordDto) { return this.maintenance.createRecord(user.id, id, dto); }
  @Get('maintenance-costs') costs(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string) { return this.maintenance.costSummary(user.id, id); }
  @Get('inspections') inspections(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string) { return this.maintenance.listInspections(user.id, id); }
  @Post('inspections') createInspection(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string, @Body() dto: CreateInspectionDto) { return this.maintenance.createInspection(user.id, id, dto); }
}
