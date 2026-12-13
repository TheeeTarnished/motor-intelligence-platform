/**
 * Schedule maths for category-scoped rules (docs/rencana-sistem-perawatan-matic.md, decisions B and G):
 * - "jatuh tempo" (due) when the lower bound of the sourced interval is reached,
 * - "terlewat" (overdue) when the upper bound is reached,
 * - with a heavy-use profile the lower bound is already "terlewat" (source: "ambil batas bawah interval").
 * Nothing is computed without a recorded service for the task: no start date is guessed.
 */

export type Task = 'inspect' | 'clean' | 'adjust' | 'replace' | 'service';
export type ScheduleStatus = 'overdue' | 'due' | 'upcoming' | 'unknown';

export const TASK_LABELS: Record<Task, string> = {
  inspect: 'Cek',
  clean: 'Bersihkan',
  adjust: 'Cek & setel',
  replace: 'Ganti',
  service: 'Servis',
};

const DAY_MS = 24 * 60 * 60 * 1000;

export function addUtcMonths(date: Date, months: number): Date {
  const result = new Date(date);
  const day = result.getUTCDate();
  result.setUTCDate(1);
  result.setUTCMonth(result.getUTCMonth() + months);
  const lastDay = new Date(Date.UTC(result.getUTCFullYear(), result.getUTCMonth() + 1, 0)).getUTCDate();
  result.setUTCDate(Math.min(day, lastDay));
  return result;
}

/** Task a stored item stands for. Items saved before tasks existed: a replacement record counts as "replace", anything else as general "service". */
export function itemTask(item: { task?: string | null }, recordType?: string | null): Task {
  if (item.task) return item.task as Task;
  return recordType === 'replacement' ? 'replace' : 'service';
}

/** A replacement also renews every lighter task on the same part; a general service renews inspect/clean/adjust. */
export function taskCovers(done: Task, required: Task): boolean {
  if (done === required || done === 'replace') return true;
  return done === 'service' && (required === 'inspect' || required === 'clean' || required === 'adjust');
}

export interface IntervalRule {
  intervalKm?: number | null;
  intervalKmMax?: number | null;
  intervalMonths?: number | null;
  intervalMonthsMax?: number | null;
}

export interface Baseline {
  performedAt: Date;
  odometerValue?: number | null;
}

export interface Evaluation {
  status: ScheduleStatus;
  dueOdometer: number | null;
  dueDate: Date | null;
  overdueOdometer: number | null;
  overdueDate: Date | null;
  /** Km / days left until the next threshold that has not been reached yet (negative once overdue). */
  remainingKm: number | null;
  remainingDays: number | null;
  /** Remaining share of the interval to the "terlewat" point, used only by the diagnosis score. */
  conditionPercent: number | null;
}

export function evaluateRecurring(
  rule: IntervalRule,
  baseline: Baseline | null,
  currentOdometer: number,
  heavyUse: boolean,
  now = new Date(),
  /** Extra wear from heavy riding (riding-wear.ts): km the part has "felt" on top of the odometer. */
  extraKm = 0,
): Evaluation {
  const empty: Evaluation = {
    status: 'unknown', dueOdometer: null, dueDate: null, overdueOdometer: null, overdueDate: null,
    remainingKm: null, remainingDays: null, conditionPercent: null,
  };
  if (!baseline) return empty;

  const kmMin = rule.intervalKm ?? null;
  const kmMax = heavyUse ? kmMin : (rule.intervalKmMax ?? kmMin);
  const moMin = rule.intervalMonths ?? null;
  const moMax = heavyUse ? moMin : (rule.intervalMonthsMax ?? moMin);
  const baseKm = baseline.odometerValue ?? null;

  const dueOdometer = kmMin && baseKm != null ? baseKm + kmMin : null;
  const overdueOdometer = kmMax && baseKm != null ? baseKm + kmMax : null;
  const dueDate = moMin ? addUtcMonths(baseline.performedAt, moMin) : null;
  const overdueDate = moMax ? addUtcMonths(baseline.performedAt, moMax) : null;
  if (dueOdometer == null && dueDate == null) return empty;

  // The part counts the odometer plus the extra wear; the odometer itself is not changed.
  const worn = currentOdometer + Math.max(0, extraKm);
  const reached = (km: number | null, date: Date | null) =>
    (km != null && worn >= km) || (date != null && now >= date);
  const status: ScheduleStatus = reached(overdueOdometer, overdueDate) ? 'overdue' : reached(dueOdometer, dueDate) ? 'due' : 'upcoming';

  const targetKm = status === 'upcoming' ? dueOdometer : overdueOdometer;
  const targetDate = status === 'upcoming' ? dueDate : overdueDate;
  const remainingKm = targetKm != null ? targetKm - worn : null;
  const remainingDays = targetDate ? Math.ceil((targetDate.getTime() - now.getTime()) / DAY_MS) : null;

  const ratios: number[] = [];
  if (overdueOdometer != null && baseKm != null && kmMax) ratios.push(Math.max(0, worn - baseKm) / kmMax);
  if (overdueDate) {
    const span = (overdueDate.getTime() - baseline.performedAt.getTime()) / DAY_MS;
    if (span > 0) ratios.push(Math.max(0, (now.getTime() - baseline.performedAt.getTime()) / DAY_MS) / span);
  }
  const conditionPercent = ratios.length ? Math.round(Math.min(100, Math.max(0, 100 - Math.max(...ratios) * 100))) : null;

  return { status, dueOdometer, dueDate, overdueOdometer, overdueDate, remainingKm, remainingDays, conditionPercent };
}

const STATUS_ORDER: Record<ScheduleStatus, number> = { overdue: 0, due: 1, upcoming: 2, unknown: 3 };

/** Overdue first, then due, then upcoming (closest first), then the ones that still need a last-service record. */
export function compareSchedules(
  a: { status: ScheduleStatus; remainingKm: number | null; remainingDays: number | null },
  b: { status: ScheduleStatus; remainingKm: number | null; remainingDays: number | null },
): number {
  if (STATUS_ORDER[a.status] !== STATUS_ORDER[b.status]) return STATUS_ORDER[a.status] - STATUS_ORDER[b.status];
  const ak = a.remainingKm ?? Number.MAX_SAFE_INTEGER;
  const bk = b.remainingKm ?? Number.MAX_SAFE_INTEGER;
  if (ak !== bk) return ak - bk;
  return (a.remainingDays ?? Number.MAX_SAFE_INTEGER) - (b.remainingDays ?? Number.MAX_SAFE_INTEGER);
}

export const CATEGORY_LABELS: Record<string, string> = {
  matic: 'motor matic',
  manual_non_clutch: 'motor gigi biasa (tanpa kopling tangan)',
  manual_clutch: 'motor kopling',
};

/** Motor facts a rule may require (MaintenanceRule.requires). */
export interface MotorFacts {
  fuelSystem?: string | null;
  frontBrakeType?: string | null;
  rearBrakeType?: string | null;
  clutchType?: string | null;
}

export const FACT_LABELS: Record<string, string> = {
  fuelSystem: 'sistem bahan bakar (injeksi/karburator)',
  frontBrakeType: 'jenis rem depan',
  rearBrakeType: 'jenis rem belakang',
  anyBrakeType: 'jenis rem depan dan belakang',
  clutchType: 'jenis kopling (kabel/hidrolik)',
};

/**
 * 'met' / 'unmet' when the motor's facts answer every requirement; 'unknown' (with the missing facts)
 * when the user has not told us yet. Unknown never becomes a schedule: it is shown as a note instead.
 */
export function checkRequirements(requires: unknown, facts: MotorFacts): { status: 'met' | 'unmet' | 'unknown'; missing: string[] } {
  if (!requires || typeof requires !== 'object') return { status: 'met', missing: [] };
  const req = requires as Record<string, string>;
  const value = (v?: string | null) => (v ?? '').trim().toLowerCase() || null;
  const missing: string[] = [];
  let unmet = false;
  for (const key of ['fuelSystem', 'frontBrakeType', 'rearBrakeType', 'clutchType'] as const) {
    if (!req[key]) continue;
    const actual = value(facts[key]);
    if (!actual) missing.push(key);
    else if (actual !== req[key]) unmet = true;
  }
  if (req.anyBrakeType) {
    const front = value(facts.frontBrakeType);
    const rear = value(facts.rearBrakeType);
    if (front !== req.anyBrakeType && rear !== req.anyBrakeType) {
      if (!front || !rear) missing.push('anyBrakeType');
      else unmet = true;
    }
  }
  if (unmet) return { status: 'unmet', missing: [] };
  return missing.length ? { status: 'unknown', missing } : { status: 'met', missing: [] };
}
