import { Body, Controller, Get, Param, ParseUUIDPipe, Post, UseGuards, Delete } from '@nestjs/common';
import { AuthenticatedUser, CurrentUser } from '../common/current-user.decorator';
import { JwtAuthGuard } from '../auth/auth.guard';
import { AnswerDiagnosticDto, StartDiagnosticDto } from './diagnostic.dto';
import { DiagnosticService } from './diagnostic.service';

@Controller('diagnostics')
@UseGuards(JwtAuthGuard)
export class DiagnosticController {
  constructor(private readonly diagnostics: DiagnosticService) {}
  @Post('sessions') start(@CurrentUser() user: AuthenticatedUser, @Body() dto: StartDiagnosticDto) { return this.diagnostics.start(user.id, dto); }
  @Get('sessions/:id') get(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string) { return this.diagnostics.get(user.id, id); }
  @Post('sessions/:id/answers') answer(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string, @Body() dto: AnswerDiagnosticDto) { return this.diagnostics.answer(user.id, id, dto); }
  @Post('sessions/:id/save') save(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string) { return this.diagnostics.save(user.id, id); }
  @Get('sessions/:id/result') result(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string) { return this.diagnostics.result(user.id, id); }
  @Delete('sessions/:id') remove(@CurrentUser() user: AuthenticatedUser, @Param('id', ParseUUIDPipe) id: string) { return this.diagnostics.remove(user.id, id); }
  @Get('history') history(@CurrentUser() user: AuthenticatedUser) { return this.diagnostics.history(user.id); }
}
