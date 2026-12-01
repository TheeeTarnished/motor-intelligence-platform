import { Body, Controller, Get, Param, ParseUUIDPipe, Post, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../auth/auth.guard';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { SubmitWeeklyChecklistDto } from './checklist.dto';
import { ChecklistService } from './checklist.service';

@Controller('motorcycles/:motorcycleId/weekly-checklist')
@UseGuards(JwtAuthGuard)
export class ChecklistController {
  constructor(private readonly checklist: ChecklistService) {}
  @Get() get(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string) { return this.checklist.weekly(user.id, id); }
  @Post() submit(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string, @Body() dto: SubmitWeeklyChecklistDto) { return this.checklist.submitWeekly(user.id, id, dto); }
}
