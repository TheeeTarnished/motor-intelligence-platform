import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { MotorcyclesController } from './motorcycles.controller';
import { MotorcyclesService } from './motorcycles.service';

@Module({ imports: [AuthModule], controllers: [MotorcyclesController], providers: [MotorcyclesService], exports: [MotorcyclesService] })
export class MotorcyclesModule {}
