import {
  ConflictException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { createHash, createHmac, randomBytes, randomUUID, timingSafeEqual } from 'crypto';
import { PrismaService } from '../common/prisma.service';
import { LoginDto, RegisterDto } from './auth.dto';

const ACCESS_TTL_SECONDS = 15 * 60;
const REFRESH_TTL_MS = 30 * 24 * 60 * 60 * 1000;

@Injectable()
export class AuthService {
  private readonly refreshSecret: string;

  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    config: ConfigService,
  ) {
    this.refreshSecret = config.get<string>('AUTH_REFRESH_TOKEN_SECRET') || '';
    if (this.refreshSecret.length < 32) {
      throw new Error('AUTH_REFRESH_TOKEN_SECRET must be configured with at least 32 characters');
    }
  }

  async register(dto: RegisterDto) {
    const email = dto.email.trim().toLowerCase();
    const db = this.prisma.db;
    const existing = await db.user.findUnique({ where: { email } });
    if (existing) throw new ConflictException({ code: 'EMAIL_IN_USE', message: 'Email is already registered' });
    const passwordHash = await bcrypt.hash(dto.password, 12);
    const user = await db.user.create({
      data: { name: dto.name.trim(), email, passwordHash, phone: dto.phone?.trim() || null },
      select: { id: true, name: true, email: true, phone: true, role: true, isActive: true, createdAt: true },
    });
    return this.issueSession(user);
  }

  async login(dto: LoginDto) {
    const user = await this.prisma.db.user.findUnique({ where: { email: dto.email.trim().toLowerCase() } });
    if (!user || !user.isActive || !(await bcrypt.compare(dto.password, user.passwordHash))) {
      throw new UnauthorizedException({ code: 'INVALID_CREDENTIALS', message: 'Email or password is incorrect' });
    }
    return this.issueSession({
      id: user.id, name: user.name, email: user.email, phone: user.phone,
      role: user.role, isActive: user.isActive, createdAt: user.createdAt,
    });
  }

  async refresh(rawToken?: string) {
    if (!rawToken) throw new UnauthorizedException({ code: 'INVALID_REFRESH_TOKEN', message: 'Refresh token is required' });
    const [tokenId, tokenSecret, proof, extra] = rawToken.split('.');
    if (!tokenId || !tokenSecret || !proof || extra || !/^[0-9a-f]{8}-[0-9a-f-]{27}$/i.test(tokenId)) {
      throw new UnauthorizedException({ code: 'INVALID_REFRESH_TOKEN', message: 'Refresh token is invalid' });
    }
    const expectedProof = createHmac('sha256', this.refreshSecret).update(`${tokenId}.${tokenSecret}`).digest();
    const suppliedProof = Buffer.from(proof, 'hex');
    if (suppliedProof.length !== expectedProof.length || !timingSafeEqual(expectedProof, suppliedProof)) {
      throw new UnauthorizedException({ code: 'INVALID_REFRESH_TOKEN', message: 'Refresh token is invalid' });
    }
    const tokenHash = this.hashToken(rawToken);
    const replacement = await this.prisma.db.$transaction(async (tx: any) => {
      const stored = await tx.refreshToken.findUnique({ where: { id: tokenId } });
      if (!stored || stored.tokenHash !== tokenHash || stored.revokedAt || stored.expiresAt <= new Date()) {
        throw new UnauthorizedException({ code: 'INVALID_REFRESH_TOKEN', message: 'Refresh token is invalid or revoked' });
      }
      const revoked = await tx.refreshToken.updateMany({
        where: { id: stored.id, revokedAt: null, tokenHash }, data: { revokedAt: new Date() },
      });
      if (revoked.count !== 1) throw new UnauthorizedException({ code: 'INVALID_REFRESH_TOKEN', message: 'Refresh token was already used' });
      const user = await tx.user.findUnique({ where: { id: stored.userId } });
      if (!user?.isActive) throw new UnauthorizedException();
      return { user, ...await this.createRefreshToken(tx, user.id) };
    });
    return this.formatSession(replacement.user, replacement.refreshToken);
  }

  async logout(rawToken?: string) {
    if (!rawToken) return { loggedOut: true };
    const hash = this.hashToken(rawToken);
    await this.prisma.db.refreshToken.updateMany({ where: { tokenHash: hash, revokedAt: null }, data: { revokedAt: new Date() } });
    return { loggedOut: true };
  }

  private async issueSession(user: any) {
    const { refreshToken } = await this.createRefreshToken(this.prisma.db, user.id);
    return this.formatSession(user, refreshToken);
  }

  private async createRefreshToken(client: any, userId: string): Promise<{ refreshToken: string }> {
    const id = randomUUID();
    const tokenSecret = randomBytes(32).toString('base64url');
    const proof = createHmac('sha256', this.refreshSecret).update(`${id}.${tokenSecret}`).digest('hex');
    const refreshToken = `${id}.${tokenSecret}.${proof}`;
    await client.refreshToken.create({
      data: { id, userId, tokenHash: this.hashToken(refreshToken), expiresAt: new Date(Date.now() + REFRESH_TTL_MS) },
    });
    return { refreshToken };
  }

  private formatSession(user: any, refreshToken: string) {
    const accessToken = this.jwt.sign(
      { sub: user.id, email: user.email, role: user.role }, { expiresIn: ACCESS_TTL_SECONDS },
    );
    const { passwordHash: _passwordHash, ...safeUser } = user;
    return { user: safeUser, accessToken, refreshToken, tokenType: 'Bearer', expiresIn: ACCESS_TTL_SECONDS };
  }

  private hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }
}
