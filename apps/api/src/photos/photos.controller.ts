import { Controller, Delete, Get, Param, ParseUUIDPipe, Post, Res, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Response } from 'express';
import { JwtAuthGuard } from '../auth/auth.guard';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { MAX_PHOTO_BYTES, PhotosService } from './photos.service';

@Controller('motorcycles/:motorcycleId/maintenance-records/:recordId/photos')
@UseGuards(JwtAuthGuard)
export class PhotosController {
  constructor(private readonly photos: PhotosService) {}

  @Post()
  @UseInterceptors(FileInterceptor('photo', { limits: { fileSize: MAX_PHOTO_BYTES, files: 1 } }))
  upload(
    @CurrentUser() user: AuthenticatedUser,
    @Param('motorcycleId', ParseUUIDPipe) motorcycleId: string,
    @Param('recordId', ParseUUIDPipe) recordId: string,
    @UploadedFile() file?: { buffer: Buffer; size: number },
  ) {
    return this.photos.upload(user.id, motorcycleId, recordId, file);
  }

  @Get()
  list(@CurrentUser() user: AuthenticatedUser, @Param('motorcycleId', ParseUUIDPipe) motorcycleId: string, @Param('recordId', ParseUUIDPipe) recordId: string) {
    return this.photos.list(user.id, motorcycleId, recordId);
  }

  /** Raw image bytes, owner only. Sent directly so the JSON response wrapper is not applied. */
  @Get(':photoId')
  async get(
    @CurrentUser() user: AuthenticatedUser,
    @Param('motorcycleId', ParseUUIDPipe) motorcycleId: string,
    @Param('recordId', ParseUUIDPipe) recordId: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
    @Res() response: Response,
  ) {
    const photo = await this.photos.get(user.id, motorcycleId, recordId, photoId);
    response
      .status(200)
      .set({
        'Content-Type': photo.mimeType,
        'Content-Length': String(photo.sizeBytes),
        'Cache-Control': 'private, no-store',
        'X-Content-Type-Options': 'nosniff',
        'Content-Disposition': 'inline',
      })
      .end(Buffer.from(photo.data));
  }

  @Delete(':photoId')
  remove(
    @CurrentUser() user: AuthenticatedUser,
    @Param('motorcycleId', ParseUUIDPipe) motorcycleId: string,
    @Param('recordId', ParseUUIDPipe) recordId: string,
    @Param('photoId', ParseUUIDPipe) photoId: string,
  ) {
    return this.photos.remove(user.id, motorcycleId, recordId, photoId);
  }
}
