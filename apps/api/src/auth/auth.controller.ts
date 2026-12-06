import { Body, Controller, HttpCode, Post, Req } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Request } from 'express';
import { AuthService } from './auth.service';
import {
  ChallengeDto, ForgotPasswordDto, LoginDto, RefreshDto, RegisterDto, ResetPasswordDto, VerifyCodeDto,
} from './auth.dto';

/** Per-IP limit for endpoints that send email or check a code, on top of the per-account limits in AuthService. */
const STRICT = { default: { limit: 10, ttl: 60_000 } };

@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Throttle(STRICT)
  @Post('register')
  register(@Body() dto: RegisterDto) { return this.auth.register(dto); }

  @Throttle(STRICT)
  @Post('login')
  login(@Body() dto: LoginDto) { return this.auth.login(dto); }

  @Throttle(STRICT)
  @HttpCode(200)
  @Post('verify-code')
  verifyCode(@Body() dto: VerifyCodeDto) { return this.auth.verifyCode(dto); }

  @Throttle(STRICT)
  @HttpCode(200)
  @Post('resend-code')
  resendCode(@Body() dto: ChallengeDto) { return this.auth.resendCode(dto.challengeId); }

  @Throttle(STRICT)
  @HttpCode(200)
  @Post('forgot-password')
  forgotPassword(@Body() dto: ForgotPasswordDto) { return this.auth.forgotPassword(dto); }

  @Throttle(STRICT)
  @HttpCode(200)
  @Post('reset-password')
  resetPassword(@Body() dto: ResetPasswordDto) { return this.auth.resetPassword(dto); }

  @HttpCode(200)
  @Post('demo')
  demo() { return this.auth.demo(); }

  @Post('refresh')
  refresh(@Body() dto: RefreshDto, @Req() request: Request) { return this.auth.refresh(dto.refreshToken || this.bearerToken(request)); }

  @Post('logout')
  logout(@Body() dto: RefreshDto, @Req() request: Request) { return this.auth.logout(dto.refreshToken || this.bearerToken(request)); }

  private bearerToken(request: Request): string | undefined {
    const header = request.headers.authorization;
    return header?.startsWith('Bearer ') ? header.slice(7) : undefined;
  }
}
