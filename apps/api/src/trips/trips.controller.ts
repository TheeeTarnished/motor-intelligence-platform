import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Post, Query, UseGuards } from '@nestjs/common';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { AssignTripDto, CreateTripDto, RidingPatternQueryDto, TripsQueryDto } from './trips.dto';
import { TripsService } from './trips.service';

@Controller('trips')
@UseGuards(JwtAuthGuard)
export class TripsController {
  constructor(private readonly trips: TripsService) {}

  @Get('pattern') pattern(@CurrentUser() user: AuthenticatedUser, @Query() q: RidingPatternQueryDto) { return this.trips.pattern(user.id, q); }
  @Get() list(@CurrentUser() user: AuthenticatedUser, @Query() q: TripsQueryDto) { return this.trips.list(user.id, q); }
  @Post() create(@CurrentUser() user: AuthenticatedUser, @Body() dto: CreateTripDto) { return this.trips.create(user.id, dto); }
  @Post(':id/assign') assign(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: AssignTripDto) { return this.trips.assign(user.id, id, dto); }
  @Delete(':id') remove(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string) { return this.trips.remove(user.id, id); }
}
