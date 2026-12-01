import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { PublicServiceHistoryController, ServiceHistoryPdfController, SharingController } from './sharing.controller';
import { SharingService } from './sharing.service';

@Module({ imports: [AuthModule], controllers: [SharingController, ServiceHistoryPdfController, PublicServiceHistoryController], providers: [SharingService], exports: [SharingService] })
export class SharingModule {}
