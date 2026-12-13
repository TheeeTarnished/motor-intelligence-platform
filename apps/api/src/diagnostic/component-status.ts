/**
 * Per-component status for Beranda, Semua Komponen and Detail Komponen
 * (docs/rencana-beranda-kondisi-komponen.md, decisions N1-N4, N8).
 *
 * Two different numbers, never mixed up:
 * - intervalPercent: how much of the sourced service interval is left (from the schedule).
 * - conditionPercent: only with a saved, still valid AI inspection: min(frozen symptom score, interval left).
 * Nothing here decays a score by guess; usage after an inspection lowers the condition through the interval only.
 */
import { GOOD_THRESHOLD, REPLACE_NOW_THRESHOLD } from './scoring';

export type ComponentStatusCode = 'replace' | 'overdue' | 'check' | 'soon' | 'good' | 'as_needed' | 'no_data' | 'unchecked';

export const STATUS_LABELS: Record<ComponentStatusCode, string> = {
  replace: 'Perlu Diganti',
  overdue: 'Terlambat Servis',
  check: 'Perlu Diperiksa',
  soon: 'Mendekati Jadwal',
  good: 'Baik',
  as_needed: 'Saat ada gejala',
  no_data: 'Data belum cukup',
  unchecked: 'Belum diperiksa',
};

/** Beranda order; statuses without a priority are only listed in Semua Komponen. */
export const STATUS_PRIORITY: Partial<Record<ComponentStatusCode, number>> = { replace: 1, overdue: 2, check: 3, soon: 4 };

/** N3: "Mendekati jadwal" when at most 20% of the lower interval bound is left. */
export const NEAR_SHARE = 0.2;
/** N4: an inspection of a component without a sourced rule needs a re-check after 30 days or 1,000 km. */
export const RECHECK_DAYS = 30;
export const RECHECK_KM = 1000;
/** An average km/day needs at least 2 odometer readings spanning at least this many days (approved 2026-12-13). */
export const MIN_ESTIMATE_SPAN_DAYS = 7;

const DAY_MS = 24 * 60 * 60 * 1000;
const AVG_MONTH_DAYS = 30.44;

export interface ScheduleItem {
  task: string;
  taskLabel: string;
  status: 'overdue' | 'due' | 'upcoming' | 'unknown';
  remainingKm: number | null;
  remainingDays: number | null;
  conditionPercent: number | null;
  interval?: { kmMin?: number | null; monthsMin?: number | null; atKm?: number | null } | null;
}

export interface SavedInspection {
  sessionId: string;
  completedAt: Date;
  odometerValue: number | null;
  symptomPercent: number | null;
  safetyWarning: boolean;
  recommendation: string | null;
}

export interface ServiceEvent {
  performedAt: Date;
  createdAt: Date;
}

export interface ComponentInput {
  name: string;
  schedules: ScheduleItem[];
  /** Rules kept as notes because a motor fact is missing (e.g. jenis rem). */
  missingFacts: string[];
  /** Symptom-only or conditional rules exist for this component. */
  asNeeded: boolean;
  inspection: SavedInspection | null;
  services: ServiceEvent[];
  currentOdometer: number;
  kmPerDay: number | null;
  now: Date;
}

const fmtKm = (km: number) => `${Math.round(km).toLocaleString('id-ID')} km`;

/** A service or replacement recorded after the inspection makes it stale (N1). Backfilled older services do not. */
export function inspectionIsStale(inspection: SavedInspection, services: ServiceEvent[]): boolean {
  const done = inspection.completedAt.getTime();
  return services.some((service) =>
    service.performedAt.getTime() > done
    || (service.createdAt.getTime() > done && service.performedAt.getTime() >= done - DAY_MS));
}

function isNear(schedule: ScheduleItem): boolean {
  if (schedule.status !== 'upcoming') return false;
  const kmBound = schedule.interval?.kmMin ?? schedule.interval?.atKm ?? null;
  if (schedule.remainingKm != null && kmBound && schedule.remainingKm <= kmBound * NEAR_SHARE) return true;
  const months = schedule.interval?.monthsMin ?? null;
  return schedule.remainingDays != null && !!months && schedule.remainingDays <= months * AVG_MONTH_DAYS * NEAR_SHARE;
}

/** Average km per day from odometer readings, or null when they span less than MIN_ESTIMATE_SPAN_DAYS. */
export function averageKmPerDay(logs: { odometerValue: number; recordedAt: Date }[]): number | null {
  if (logs.length < 2) return null;
  const sorted = [...logs].sort((a, b) => a.recordedAt.getTime() - b.recordedAt.getTime());
  const first = sorted[0];
  const last = sorted[sorted.length - 1];
  const days = (last.recordedAt.getTime() - first.recordedAt.getTime()) / DAY_MS;
  if (days < MIN_ESTIMATE_SPAN_DAYS || last.odometerValue <= first.odometerValue) return null;
  return Math.round(((last.odometerValue - first.odometerValue) / days) * 10) / 10;
}

export function evaluateComponent(input: ComponentInput) {
  const { schedules, inspection, now } = input;
  const lead = schedules.find((s) => s.status !== 'unknown') ?? schedules[0] ?? null;
  const intervals = schedules.map((s) => s.conditionPercent).filter((p): p is number => p != null);
  const intervalPercent = intervals.length ? Math.min(...intervals) : null;

  const stale = inspection ? inspectionIsStale(inspection, input.services) : false;
  const valid = inspection && !stale ? inspection : null;
  const daysAgo = inspection ? Math.max(0, Math.floor((now.getTime() - inspection.completedAt.getTime()) / DAY_MS)) : null;
  const kmAgo = inspection?.odometerValue != null ? Math.max(0, input.currentOdometer - inspection.odometerValue) : null;
  const recheck = !!valid && !schedules.length && ((daysAgo ?? 0) > RECHECK_DAYS || (kmAgo ?? 0) > RECHECK_KM);

  let conditionPercent: number | null = null;
  const basis: string[] = [];
  if (valid) {
    const parts = [valid.symptomPercent, intervalPercent].filter((p): p is number => p != null);
    conditionPercent = parts.length ? Math.min(...parts) : null;
    const when = valid.completedAt.toISOString().slice(0, 10);
    if (valid.symptomPercent != null) basis.push(`inspeksi ${when}${valid.odometerValue != null ? ` di ${fmtKm(valid.odometerValue)}` : ''}: skor gejala ${valid.symptomPercent}%`);
    if (intervalPercent != null) basis.push(`sisa interval servis ${intervalPercent}%`);
  }

  const reasons: string[] = [];
  let status: ComponentStatusCode;
  if (valid?.safetyWarning || (conditionPercent != null && conditionPercent < REPLACE_NOW_THRESHOLD)) {
    status = 'replace';
    reasons.push(valid?.safetyWarning ? 'Jawaban inspeksi memicu peringatan keselamatan' : `Kondisi ${conditionPercent}%`);
  } else if (schedules.some((s) => s.status === 'overdue')) {
    status = 'overdue';
    reasons.push('Melewati batas atas interval servis');
  } else if (conditionPercent != null && conditionPercent < GOOD_THRESHOLD) {
    status = 'check';
    reasons.push(`Kondisi ${conditionPercent}%`);
  } else if (schedules.some((s) => s.status === 'due')) {
    status = 'check';
    reasons.push('Sudah jatuh tempo servis');
  } else if (recheck) {
    status = 'check';
    reasons.push(`Diperiksa ${daysAgo} hari${kmAgo != null ? ` / ${fmtKm(kmAgo)}` : ''} lalu, perlu diperiksa ulang`);
  } else if (schedules.some(isNear)) {
    status = 'soon';
    reasons.push('Sisa interval tinggal sedikit');
  } else if (conditionPercent != null || schedules.some((s) => s.status === 'upcoming')) {
    status = 'good';
  } else if (valid) {
    status = 'no_data';
    reasons.push('Jawaban inspeksi belum cukup untuk menilai kondisi');
  } else if (schedules.length || input.missingFacts.length) {
    status = 'no_data';
    reasons.push(input.missingFacts.length && !schedules.length
      ? `Lengkapi data motor: ${input.missingFacts.join(', ')}`
      : 'Catat servis atau penggantian terakhir agar jadwal bisa dihitung');
  } else if (input.asNeeded) {
    status = 'as_needed';
  } else {
    status = 'unchecked';
  }

  const remainingKm = lead?.remainingKm ?? null;
  let estimateDays: number | null = null;
  let estimateBasis: string | null = null;
  if (lead && lead.status !== 'unknown') {
    const fromKm = input.kmPerDay && remainingKm != null && remainingKm > 0 ? Math.ceil(remainingKm / input.kmPerDay) : null;
    const candidates = [fromKm, lead.remainingDays != null && lead.remainingDays > 0 ? lead.remainingDays : null].filter((d): d is number => d != null);
    if (candidates.length) {
      estimateDays = Math.min(...candidates);
      estimateBasis = estimateDays === fromKm ? `rata-rata ${input.kmPerDay} km/hari dari riwayat odometer` : 'batas bulan interval servis';
    }
  }
  // Shown as "Belum cukup data" when the km-based estimate needs more odometer history.
  const estimateMissing = estimateDays == null && lead && lead.status !== 'unknown' && remainingKm != null && remainingKm > 0 && !input.kmPerDay
    ? `Butuh minimal 2 catatan odometer berjarak ${MIN_ESTIMATE_SPAN_DAYS} hari`
    : null;

  return {
    status,
    statusLabel: STATUS_LABELS[status],
    priority: STATUS_PRIORITY[status] ?? null,
    reasons,
    conditionPercent,
    conditionBasis: basis.length ? basis.join(' · ') : null,
    intervalPercent,
    remainingKm,
    remainingDays: lead?.remainingDays ?? null,
    estimateDays,
    estimateBasis,
    estimateMissing,
    nextTask: lead ? { task: lead.task, label: lead.taskLabel, status: lead.status } : null,
    inspection: inspection ? {
      sessionId: inspection.sessionId,
      completedAt: inspection.completedAt,
      odometerValue: inspection.odometerValue,
      symptomPercent: inspection.symptomPercent,
      safetyWarning: inspection.safetyWarning,
      daysAgo,
      kmAgo,
      stale,
      recheck,
    } : null,
    recommendation: recommendationFor(status, input.name, lead, valid, input.missingFacts),
  };
}

function recommendationFor(
  status: ComponentStatusCode,
  name: string,
  lead: ScheduleItem | null,
  inspection: SavedInspection | null,
  missingFacts: string[],
): string {
  const part = name.toLowerCase();
  const task = lead ? `${lead.taskLabel.toLowerCase()} ${part}` : part;
  const left = lead?.remainingKm != null && lead.remainingKm > 0 ? ` ± ${fmtKm(lead.remainingKm)} lagi` : '';
  if (inspection?.recommendation && (status === 'replace' || (status === 'check' && lead?.status !== 'due'))) return inspection.recommendation;
  switch (status) {
    case 'replace': return `Segera periksakan ${part} ke bengkel.`;
    case 'overdue': return `Jadwal ${task} sudah terlewat. Lakukan secepatnya lalu catat di aplikasi.`;
    case 'check': return lead?.status === 'due' ? `Sudah waktunya ${task}.` : `Lakukan inspeksi ulang ${part} atau periksakan ke bengkel.`;
    case 'soon': return `Siapkan ${task}${left}.`;
    case 'good': return lead ? `Belum perlu tindakan. Jadwal berikutnya: ${task}${left}.` : 'Belum perlu tindakan.';
    case 'no_data': return missingFacts.length && !lead
      ? `Lengkapi ${missingFacts.join(', ')} di data motor agar kebutuhan servis bisa ditentukan.`
      : `Catat kapan terakhir ${part} diservis atau diganti agar jadwal bisa dihitung.`;
    case 'as_needed': return `Tidak ada jadwal tetap. Periksakan ${part} bila muncul tanda bahaya.`;
    default: return `Lakukan inspeksi AI untuk menilai kondisi ${part}.`;
  }
}

/** Beranda order: priority first, then the lower number, then name. */
export function compareByPriority(
  a: { priority: number | null; conditionPercent: number | null; intervalPercent: number | null; name: string },
  b: { priority: number | null; conditionPercent: number | null; intervalPercent: number | null; name: string },
): number {
  const pa = a.priority ?? 99;
  const pb = b.priority ?? 99;
  if (pa !== pb) return pa - pb;
  const va = a.conditionPercent ?? a.intervalPercent ?? 101;
  const vb = b.conditionPercent ?? b.intervalPercent ?? 101;
  if (va !== vb) return va - vb;
  return a.name.localeCompare(b.name, 'id');
}
