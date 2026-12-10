import { PATTERN_DAYS, ridingPattern, TripRoad } from '../trips/trip-math';

/** Fewer analysed trips than this say too little about how the motorcycle is ridden. */
export const MIN_TRIPS_FOR_CONTEXT = 3;

/**
 * How the motorcycle was ridden over the last 30 days, as plain numbers (no places, no routes).
 * Shown on the result and given to the AI as background; it never changes the condition percent
 * directly. Wear from riding reaches the percent only through the sourced schedule (riding-wear.ts).
 */
export interface RidingContext {
  days: number;
  trips: number;
  kmPerDay: number;
  lancarPercent: number;
  padatPercent: number;
  macetPercent: number;
  shortStopsPer10Km: number;
  uphillKm: number | null;
  downhillKm: number | null;
  /** Extra km this part's schedule counts because of traffic and slopes, and why. */
  partExtraKm: number;
  partWearReasons: string[];
}

export function ridingContext(
  trips: (TripRoad & { stopCount?: number | null })[],
  wear: { extraKm: number; reasons: string[] } | null,
): RidingContext | null {
  const pattern = ridingPattern(trips, null);
  if (pattern.analyzedTrips < MIN_TRIPS_FOR_CONTEXT) return null;
  const total = pattern.ridingSeconds.macet + pattern.ridingSeconds.padat + pattern.ridingSeconds.lancar;
  const pct = (seconds: number) => (total > 0 ? Math.round((seconds / total) * 100) : 0);
  const meters = trips.reduce((sum, t) => sum + (t.slowSeconds == null ? 0 : t.distanceMeters), 0);
  const km = (m: number | null) => (m == null ? null : Math.round(m / 100) / 10);
  return {
    days: PATTERN_DAYS,
    trips: pattern.analyzedTrips,
    kmPerDay: Math.round((trips.reduce((sum, t) => sum + t.distanceMeters, 0) / 1000 / PATTERN_DAYS) * 10) / 10,
    lancarPercent: pct(pattern.ridingSeconds.lancar),
    padatPercent: pct(pattern.ridingSeconds.padat),
    macetPercent: pct(pattern.ridingSeconds.macet),
    shortStopsPer10Km: meters > 0 ? Math.round((pattern.stopCount / (meters / 10_000)) * 10) / 10 : 0,
    uphillKm: km(pattern.uphillMeters),
    downhillKm: km(pattern.downhillMeters),
    partExtraKm: wear?.extraKm ?? 0,
    partWearReasons: wear?.reasons ?? [],
  };
}
