import { Body, Controller, Delete, Get, Param, ParseUUIDPipe, Post, Res, UseGuards } from '@nestjs/common';
import { Response } from 'express';
import { IsIn, IsOptional } from 'class-validator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { renderServiceHistoryPdf } from './service-history-pdf';
import { SHARE_EXPIRY_DAYS, SharingService } from './sharing.service';

async function sendPdf(response: Response, history: Parameters<typeof renderServiceHistoryPdf>[0], cache: string) {
  const pdf = await renderServiceHistoryPdf(history);
  response.status(200).set({
    'Content-Type': 'application/pdf',
    'Content-Length': String(pdf.length),
    'Content-Disposition': 'attachment; filename="riwayat-servis.pdf"',
    'Cache-Control': cache,
  }).end(pdf);
}

export class CreateShareLinkDto {
  @IsOptional() @IsIn(SHARE_EXPIRY_DAYS) expiresInDays?: number;
}

@Controller('motorcycles/:motorcycleId/share-links')
@UseGuards(JwtAuthGuard)
export class SharingController {
  constructor(private readonly sharing: SharingService) {}
  @Post() create(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string, @Body() dto: CreateShareLinkDto) { return this.sharing.create(user.id, id, dto.expiresInDays); }
  @Get() list(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string) { return this.sharing.list(user.id, id); }
  @Delete(':linkId') revoke(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string, @Param('linkId', ParseUUIDPipe) linkId: string) { return this.sharing.revoke(user.id, id, linkId); }
}

@Controller('motorcycles/:motorcycleId/service-history')
@UseGuards(JwtAuthGuard)
export class ServiceHistoryPdfController {
  constructor(private readonly sharing: SharingService) {}
  @Get('pdf')
  async pdf(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) id: string, @Res() response: Response) {
    await sendPdf(response, await this.sharing.ownerHistory(user.id, id), 'private, no-store');
  }
}

/** Public, read-only. Access is granted only by an unexpired, unrevoked token. */
@Controller('public/service-history')
export class PublicServiceHistoryController {
  constructor(private readonly sharing: SharingService) {}
  @Get(':token') get(@Param('token') token: string) { return this.sharing.publicHistory(token); }
  @Get(':token/pdf')
  async pdf(@Param('token') token: string, @Res() response: Response) {
    await sendPdf(response, await this.sharing.publicHistory(token), 'no-store');
  }
}
