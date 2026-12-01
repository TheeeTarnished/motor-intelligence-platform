import { Body, Controller, Get, Patch, UseGuards } from '@nestjs/common';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { UpdateMeDto } from './users.dto';
import { UsersService } from './users.service';

@Controller('users/me')
@UseGuards(JwtAuthGuard)
export class UsersController {
  constructor(private readonly users: UsersService) {}

  @Get() me(@CurrentUser() user: AuthenticatedUser) { return this.users.me(user.id); }
  @Patch() update(@CurrentUser() user: AuthenticatedUser, @Body() dto: UpdateMeDto) { return this.users.update(user.id, dto); }
}
