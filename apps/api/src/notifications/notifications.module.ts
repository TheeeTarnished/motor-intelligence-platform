import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { ChecklistModule } from '../checklist/checklist.module';
import { NotificationsController } from './notifications.controller';
import { NotificationsService } from './notifications.service';

@Module({ imports: [AuthModule, ChecklistModule], controllers: [NotificationsController], providers: [NotificationsService] })
export class NotificationsModule {}
