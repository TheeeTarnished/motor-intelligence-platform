import { Injectable, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';

/**
 * Wraps a PrismaClient instead of extending it.
 *
 * Prisma 5.8 does not expose model delegates on the object a subclass sees
 * through `this` inside an accessor, so a `get db() { return this }` on an
 * extending class yields an object without `user`, `motorcycle`, ... delegates.
 * Holding the client as a field keeps one public instance with all delegates.
 */
@Injectable()
export class PrismaService implements OnModuleInit, OnModuleDestroy {
  private readonly client = new PrismaClient();

  /** Dynamic delegates keep this app compilable while the shared root schema evolves. */
  get db(): any {
    return this.client;
  }

  async onModuleInit(): Promise<void> {
    await this.client.$connect();
  }

  async onModuleDestroy(): Promise<void> {
    await this.client.$disconnect();
  }
}
