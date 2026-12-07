import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { APP_GUARD } from '@nestjs/core';
import { AiModule } from './ai/ai.module';
import { AuthModule } from './auth/auth.module';
import { ChecklistModule } from './checklist/checklist.module';
import { SharingModule } from './sharing/sharing.module';
import { PhotosModule } from './photos/photos.module';
import { ComponentsModule } from './components/components.module';
import { DiagnosticModule } from './diagnostic/diagnostic.module';
import { MaintenanceModule } from './maintenance/maintenance.module';
import { MotorcyclesModule } from './motorcycles/motorcycles.module';
import { NotificationsModule } from './notifications/notifications.module';
import { PrismaModule } from './common/prisma.module';
import { ScheduleModule } from './schedule/schedule.module';
import { UsersModule } from './users/users.module';
import { HealthModule } from './health/health.module';
import { TripsModule } from './trips/trips.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 100 }]),
    PrismaModule,
    AuthModule,
    UsersModule,
    MotorcyclesModule,
    ComponentsModule,
    MaintenanceModule,
    ScheduleModule,
    NotificationsModule,
    ChecklistModule,
    SharingModule,
    PhotosModule,
    DiagnosticModule,
    AiModule,
    HealthModule,
    TripsModule,
  ],
  providers: [{ provide: APP_GUARD, useClass: ThrottlerGuard }],
})
export class AppModule {}
