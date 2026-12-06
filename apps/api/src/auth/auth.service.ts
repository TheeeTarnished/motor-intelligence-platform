import {
  ConflictException,
  ForbiddenException,
  HttpException,
  HttpStatus,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { createHash, createHmac, randomBytes, randomInt, randomUUID, timingSafeEqual } from 'crypto';
import { PrismaService } from '../common/prisma.service';
import { ForgotPasswordDto, LoginDto, RegisterDto, ResetPasswordDto, VerifyCodeDto } from './auth.dto';
import { MailService } from './mail.service';

const ACCESS_TTL_SECONDS = 15 * 60;
const REFRESH_TTL_MS = 30 * 24 * 60 * 60 * 1000;
const HOUR_MS = 60 * 60 * 1000;

export type CodePurpose = 'sign_in' | 'reset_password';

/** How long a code lives, how many may be sent per hour, and how many wrong tries one code allows. */
export const CODE_POLICY: Record<CodePurpose, { ttlMinutes: number; perHour: number }> = {
  sign_in: { ttlMinutes: 10, perHour: 5 },
  reset_password: { ttlMinutes: 30, perHour: 3 },
};
export const MAX_CODE_ATTEMPTS = 5;

/** Shared demo account behind the "Akun Demo" button; never receives email. */
export const DEMO_EMAIL = 'demo@motorintelligence.com';

const SAFE_USER = { id: true, name: true, email: true, phone: true, role: true, isActive: true, createdAt: true } as const;

const invalidCode = () => new UnauthorizedException({ code: 'INVALID_CODE', message: 'Kode salah atau sudah kedaluwarsa' });
const tooManyCodes = () => new HttpException(
  { code: 'TOO_MANY_CODES', message: 'Terlalu banyak permintaan kode. Coba lagi dalam 1 jam.' },
  HttpStatus.TOO_MANY_REQUESTS,
);

@Injectable()
export class AuthService {
  private readonly refreshSecret: string;
  private readonly demoEnabled: boolean;

  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    config: ConfigService,
    private readonly mail: MailService,
  ) {
    this.refreshSecret = config.get<string>('AUTH_REFRESH_TOKEN_SECRET') || '';
    if (this.refreshSecret.length < 32) {
      throw new Error('AUTH_REFRESH_TOKEN_SECRET must be configured with at least 32 characters');
    }
    const demo = config.get<string>('AUTH_DEMO_ENABLED');
    this.demoEnabled = demo ? demo === 'true' : config.get<string>('NODE_ENV') !== 'production';
  }

  /** Creates the account and emails a sign-in code; no session until the code is entered. */
  async register(dto: RegisterDto) {
    const email = dto.email.trim().toLowerCase();
    const db = this.prisma.db;
    const existing = await db.user.findUnique({ where: { email } });
    if (existing) throw new ConflictException({ code: 'EMAIL_IN_USE', message: 'Email sudah terdaftar. Silakan masuk.' });
    const passwordHash = await bcrypt.hash(dto.password, 12);
    const user = await db.user.create({
      data: { name: dto.name.trim(), email, passwordHash, phone: dto.phone?.trim() || null },
    });
    return this.sendSignInCode(user);
  }

  /** Checks the password, then emails a sign-in code; tokens are only issued by verifyCode. */
  async login(dto: LoginDto) {
    const email = dto.email.trim().toLowerCase();
    const user = await this.prisma.db.user.findUnique({ where: { email } });
    if (!user || !user.isActive || email === DEMO_EMAIL || !(await bcrypt.compare(dto.password, user.passwordHash))) {
      throw new UnauthorizedException({ code: 'INVALID_CREDENTIALS', message: 'Email atau kata sandi salah' });
    }
    return this.sendSignInCode(user);
  }

  /**
   * Sends a fresh code for a sign-in challenge from the last hour (the caller passed the password for it).
   * A challenge already retired by an earlier resend still works, so tapping "Kirim ulang" twice is fine.
   */
  async resendCode(challengeId: string) {
    const challenge = await this.prisma.db.emailCode.findUnique({ where: { id: challengeId }, include: { user: true } });
    if (!challenge || challenge.purpose !== 'sign_in'
      || challenge.createdAt.getTime() < Date.now() - HOUR_MS || !challenge.user.isActive) {
      throw invalidCode();
    }
    return this.sendSignInCode(challenge.user);
  }

  async verifyCode(dto: VerifyCodeDto) {
    const db = this.prisma.db;
    const challenge = await db.emailCode.findUnique({ where: { id: dto.challengeId }, include: { user: true } });
    if (!challenge || challenge.purpose !== 'sign_in' || !challenge.user.isActive) throw invalidCode();
    await this.consumeCode(challenge, dto.code);
    // Entering a code that reached this inbox proves the email is real.
    const user = await db.user.update({
      where: { id: challenge.userId },
      data: { emailVerifiedAt: challenge.user.emailVerifiedAt ?? new Date() },
      select: SAFE_USER,
    });
    return this.issueSession(user);
  }

  /** Always answers the same way so the response does not reveal whether the email is registered. */
  async forgotPassword(dto: ForgotPasswordDto) {
    const email = dto.email.trim().toLowerCase();
    const user = await this.prisma.db.user.findUnique({ where: { email } });
    if (user?.isActive && email !== DEMO_EMAIL && await this.underHourlyLimit(user.id, 'reset_password')) {
      await this.sendCode(user, 'reset_password');
    }
    return { sent: true, message: 'Jika email terdaftar, kode atur ulang kata sandi sudah dikirim.' };
  }

  /** Sets the new password and signs out every session of the account. */
  async resetPassword(dto: ResetPasswordDto) {
    const db = this.prisma.db;
    const user = await db.user.findUnique({ where: { email: dto.email.trim().toLowerCase() } });
    if (!user?.isActive) throw invalidCode();
    const challenge = await db.emailCode.findFirst({
      where: { userId: user.id, purpose: 'reset_password', usedAt: null },
      orderBy: { createdAt: 'desc' },
    });
    if (!challenge) throw invalidCode();
    await this.consumeCode(challenge, dto.code);
    const now = new Date();
    const passwordHash = await bcrypt.hash(dto.password, 12);
    await db.$transaction([
      db.user.update({
        where: { id: user.id },
        data: { passwordHash, sessionsRevokedAt: now, emailVerifiedAt: user.emailVerifiedAt ?? now },
      }),
      db.refreshToken.updateMany({ where: { userId: user.id, revokedAt: null }, data: { revokedAt: now } }),
    ]);
    return { reset: true, message: 'Kata sandi sudah diganti. Silakan masuk dengan kata sandi baru.' };
  }

  /** "Akun Demo": signs into the shared demo account without a code. Off in production unless AUTH_DEMO_ENABLED=true. */
  async demo() {
    if (!this.demoEnabled) throw new ForbiddenException({ code: 'DEMO_DISABLED', message: 'Akun demo tidak tersedia' });
    const db = this.prisma.db;
    const user = await db.user.findUnique({ where: { email: DEMO_EMAIL }, select: SAFE_USER })
      ?? await db.user.create({
        data: {
          name: 'Demo User', email: DEMO_EMAIL,
          passwordHash: await bcrypt.hash(randomBytes(32).toString('hex'), 12),
        },
        select: SAFE_USER,
      });
    if (!user.isActive) throw new ForbiddenException({ code: 'DEMO_DISABLED', message: 'Akun demo tidak tersedia' });
    return this.issueSession(user);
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

  private async sendSignInCode(user: { id: string; name: string; email: string }) {
    if (!(await this.underHourlyLimit(user.id, 'sign_in'))) throw tooManyCodes();
    const challengeId = await this.sendCode(user, 'sign_in');
    return {
      codeRequired: true,
      challengeId,
      email: user.email,
      expiresIn: CODE_POLICY.sign_in.ttlMinutes * 60,
    };
  }

  private async underHourlyLimit(userId: string, purpose: CodePurpose): Promise<boolean> {
    const sent = await this.prisma.db.emailCode.count({
      where: { userId, purpose, createdAt: { gt: new Date(Date.now() - HOUR_MS) } },
    });
    return sent < CODE_POLICY[purpose].perHour;
  }

  /** Stores a new code (only its HMAC), retires older unused ones of the same purpose, and emails it. */
  private async sendCode(user: { id: string; name: string; email: string }, purpose: CodePurpose): Promise<string> {
    const db = this.prisma.db;
    const id = randomUUID();
    const code = randomInt(0, 1_000_000).toString().padStart(6, '0');
    const { ttlMinutes } = CODE_POLICY[purpose];
    const now = new Date();
    await db.$transaction([
      db.emailCode.updateMany({ where: { userId: user.id, purpose, usedAt: null }, data: { usedAt: now } }),
      db.emailCode.create({
        data: { id, userId: user.id, purpose, codeHash: this.hashCode(id, code), expiresAt: new Date(now.getTime() + ttlMinutes * 60_000) },
      }),
    ]);
    await this.mail.sendCode({ to: user.email, name: user.name, code, purpose, validMinutes: ttlMinutes });
    return id;
  }

  /** Counts the attempt first, so a code dies after MAX_CODE_ATTEMPTS wrong tries even under parallel requests. */
  private async consumeCode(challenge: { id: string; codeHash: string; expiresAt: Date; usedAt: Date | null }, code: string) {
    const db = this.prisma.db;
    if (challenge.usedAt || challenge.expiresAt <= new Date()) throw invalidCode();
    const counted = await db.emailCode.updateMany({
      where: { id: challenge.id, usedAt: null, attempts: { lt: MAX_CODE_ATTEMPTS } },
      data: { attempts: { increment: 1 } },
    });
    if (counted.count !== 1) throw invalidCode();
    const expected = Buffer.from(challenge.codeHash, 'hex');
    const supplied = Buffer.from(this.hashCode(challenge.id, code), 'hex');
    if (expected.length !== supplied.length || !timingSafeEqual(expected, supplied)) throw invalidCode();
    const used = await db.emailCode.updateMany({ where: { id: challenge.id, usedAt: null }, data: { usedAt: new Date() } });
    if (used.count !== 1) throw invalidCode();
  }

  private hashCode(challengeId: string, code: string): string {
    return createHmac('sha256', this.refreshSecret).update(`email-code:${challengeId}:${code}`).digest('hex');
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
    const { passwordHash: _passwordHash, emailVerifiedAt: _verified, sessionsRevokedAt: _revoked, ...safeUser } = user;
    return { user: safeUser, accessToken, refreshToken, tokenType: 'Bearer', expiresIn: ACCESS_TTL_SECONDS };
  }

  private hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }
}
