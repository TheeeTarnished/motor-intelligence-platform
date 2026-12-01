import { Controller, Get, Injectable, Module } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';

@Injectable()
class HealthService {
  constructor(private readonly prisma: PrismaService) {}

  async check() {
    await this.prisma.db.$queryRaw`SELECT 1`;
    return {
      status: 'ok',
      database: 'ok',
      uptimeSeconds: Math.floor(process.uptime()),
      timestamp: new Date().toISOString(),
    };
  }
}

@Controller('health')
class HealthController {
  constructor(private readonly health: HealthService) {}

  @Get()
  check() {
    return this.health.check();
  }
}

@Module({ controllers: [HealthController], providers: [HealthService] })
export class HealthModule {}
