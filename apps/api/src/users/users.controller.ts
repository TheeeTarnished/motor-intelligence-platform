import { Body, Controller, Delete, Get, Patch, Put, Res, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Response } from 'express';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { MAX_PHOTO_BYTES } from '../photos/photos.service';
import { DeleteAccountDto, UpdateMeDto } from './users.dto';
import { UsersService } from './users.service';

@Controller('users/me')
@UseGuards(JwtAuthGuard)
export class UsersController {
  constructor(private readonly users: UsersService) {}

  @Get() me(@CurrentUser() user: AuthenticatedUser) { return this.users.me(user.id); }
  @Patch() update(@CurrentUser() user: AuthenticatedUser, @Body() dto: UpdateMeDto) { return this.users.update(user.id, dto); }

  /** Permanently deletes the account and everything it owns; asks for the password again. */
  @Delete() deleteAccount(@CurrentUser() user: AuthenticatedUser, @Body() dto: DeleteAccountDto) {
    return this.users.deleteAccount(user.id, dto.password);
  }

  @Put('avatar')
  @UseInterceptors(FileInterceptor('photo', { limits: { fileSize: MAX_PHOTO_BYTES, files: 1 } }))
  setAvatar(@CurrentUser() user: AuthenticatedUser, @UploadedFile() file?: { buffer: Buffer }) {
    return this.users.setAvatar(user.id, file);
  }

  /** Raw image bytes for the signed-in user only; sent directly so the JSON wrapper is skipped. */
  @Get('avatar')
  async avatar(@CurrentUser() user: AuthenticatedUser, @Res() response: Response) {
    const avatar = await this.users.getAvatar(user.id);
    response.status(200).set({
      'Content-Type': avatar.mimeType,
      'Content-Length': String(avatar.sizeBytes),
      'Cache-Control': 'private, no-store',
      'X-Content-Type-Options': 'nosniff',
    }).end(Buffer.from(avatar.data));
  }

  @Delete('avatar') removeAvatar(@CurrentUser() user: AuthenticatedUser) { return this.users.removeAvatar(user.id); }
}
