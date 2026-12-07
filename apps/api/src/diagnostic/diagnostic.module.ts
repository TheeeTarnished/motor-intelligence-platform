import { Module } from '@nestjs/common';
import { AiModule } from '../ai/ai.module';
import { AuthModule } from '../auth/auth.module';
import { ScheduleModule } from '../schedule/schedule.module';
import { ComponentStatusController } from './component-status.controller';
import { ComponentStatusService } from './component-status.service';
import { DiagnosticController } from './diagnostic.controller';
import { DiagnosticService } from './diagnostic.service';
import { DiagnosticRetentionService } from './retention';

@Module({
  imports: [AuthModule, AiModule, ScheduleModule],
  controllers: [DiagnosticController, ComponentStatusController],
  providers: [DiagnosticService, ComponentStatusService, DiagnosticRetentionService],
})
export class DiagnosticModule {}
