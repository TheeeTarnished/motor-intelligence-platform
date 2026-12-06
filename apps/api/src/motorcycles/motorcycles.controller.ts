import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { CreateMotorcycleDto, ModelSpecsQueryDto, OdometerDto, UpdateMotorcycleDto } from './motorcycles.dto';
import { MotorcyclesService } from './motorcycles.service';

@Controller('motorcycles')
@UseGuards(JwtAuthGuard)
export class MotorcyclesController {
  constructor(private readonly motorcycles: MotorcyclesService) {}

  @Get() list(@CurrentUser() user: AuthenticatedUser) { return this.motorcycles.list(user.id); }
  @Get('specs') specs(@Query() q: ModelSpecsQueryDto) { return this.motorcycles.specs(q.brand, q.model, q.year); }
  @Post() create(@CurrentUser() user: AuthenticatedUser, @Body() dto: CreateMotorcycleDto) { return this.motorcycles.create(user.id, dto); }
  @Get(':id') get(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string) { return this.motorcycles.get(user.id, id); }
  @Patch(':id') update(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateMotorcycleDto) { return this.motorcycles.update(user.id, id, dto); }
  @Delete(':id') remove(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string) { return this.motorcycles.remove(user.id, id); }
  @Post(':id/odometer') odometer(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: OdometerDto) { return this.motorcycles.recordOdometer(user.id, id, dto); }
}
