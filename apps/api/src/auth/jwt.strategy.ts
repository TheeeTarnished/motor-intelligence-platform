import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { PrismaService } from '../common/prisma.service';

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  constructor(config: ConfigService, private readonly prisma: PrismaService) {
    const secret = config.get<string>('AUTH_ACCESS_TOKEN_SECRET');
    if (!secret || secret.length < 32) {
      throw new Error('AUTH_ACCESS_TOKEN_SECRET must be configured with at least 32 characters');
    }
    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: secret,
    });
  }

  /** Rejects tokens of deactivated users and tokens issued before a password reset signed out all sessions. */
  async validate(payload: { sub: string; email: string; role: string; iat?: number }): Promise<{ id: string; email: string; role: string }> {
    if (!payload?.sub) throw new UnauthorizedException();
    const user = await this.prisma.db.user.findUnique({
      where: { id: payload.sub }, select: { isActive: true, sessionsRevokedAt: true },
    });
    if (!user?.isActive) throw new UnauthorizedException();
    if (user.sessionsRevokedAt && (payload.iat ?? 0) * 1000 <= user.sessionsRevokedAt.getTime()) {
      throw new UnauthorizedException({ code: 'SESSION_REVOKED', message: 'Sesi sudah berakhir. Silakan masuk lagi.' });
    }
    return { id: payload.sub, email: payload.email, role: payload.role };
  }
}
