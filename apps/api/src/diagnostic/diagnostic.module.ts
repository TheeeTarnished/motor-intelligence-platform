import { Module } from '@nestjs/common';
import { AiModule } from '../ai/ai.module';
import { AuthModule } from '../auth/auth.module';
import { ScheduleModule } from '../schedule/schedule.module';
import { DiagnosticController } from './diagnostic.controller';
import { DiagnosticService } from './diagnostic.service';

@Module({ imports: [AuthModule, AiModule, ScheduleModule], controllers: [DiagnosticController], providers: [DiagnosticService] })
export class DiagnosticModule {}
