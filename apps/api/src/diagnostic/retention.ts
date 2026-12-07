import { Injectable, Logger, OnApplicationBootstrap, OnApplicationShutdown } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';
import { SAVED_STATUS } from './component-status.service';

/**
 * Retention (decision 2026-12-07, option A): AI inspections the user did not save
 * ("Simpan hasil") are deleted 6 months after they started. Saved inspections stay until the
 * user deletes them or the motorcycle is deleted, because the component condition and
 * component history are built from them.
 */
export const UNSAVED_DIAGNOSTIC_RETENTION_MONTHS = 6;

export function unsavedDiagnosticCutoff(now: Date): Date {
  const cutoff = new Date(now);
  cutoff.setMonth(cutoff.getMonth() - UNSAVED_DIAGNOSTIC_RETENTION_MONTHS);
  return cutoff;
}

/** Filter for sessions past retention: unsaved and older than the cutoff. */
export function expiredUnsavedWhere(now: Date) {
  return { status: { not: SAVED_STATUS }, startedAt: { lt: unsavedDiagnosticCutoff(now) } };
}

const DAY_MS = 24 * 60 * 60 * 1000;

/** Runs the purge when the API starts and then once a day. Questions, answers and results cascade. */
@Injectable()
export class DiagnosticRetentionService implements OnApplicationBootstrap, OnApplicationShutdown {
  private readonly logger = new Logger('DiagnosticRetention');
  private timer?: NodeJS.Timeout;

  constructor(private readonly prisma: PrismaService) {}

  onApplicationBootstrap() {
    if (process.env.NODE_ENV === 'test') return;
    void this.purge();
    this.timer = setInterval(() => void this.purge(), DAY_MS);
    this.timer.unref();
  }

  onApplicationShutdown() {
    if (this.timer) clearInterval(this.timer);
  }

  async purge(now = new Date()): Promise<number> {
    try {
      const { count } = await this.prisma.db.diagnosticSession.deleteMany({ where: expiredUnsavedWhere(now) });
      if (count > 0) this.logger.log(`Menghapus ${count} sesi pemeriksaan AI tidak disimpan yang lebih dari ${UNSAVED_DIAGNOSTIC_RETENTION_MONTHS} bulan`);
      return count;
    } catch (error) {
      this.logger.error(`Pembersihan sesi pemeriksaan gagal: ${(error as Error).message}`);
      return 0;
    }
  }
}
