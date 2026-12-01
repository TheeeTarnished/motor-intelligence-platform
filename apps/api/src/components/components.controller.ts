import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { IsOptional, IsString } from 'class-validator';
import { AuthModule } from '../auth/auth.module';
import { JwtAuthGuard } from '../auth/auth.guard';
import { ComponentsService } from './components.service';

class ComponentQuery {
  @IsOptional() @IsString() category?: string;
  @IsOptional() @IsString() driveType?: string;
  @IsOptional() @IsString() coolingType?: string;
}

@Controller('components')
@UseGuards(JwtAuthGuard)
export class ComponentsController {
  constructor(private readonly components: ComponentsService) {}
  @Get() list(@Query() query: ComponentQuery) { return this.components.list(query); }
}
