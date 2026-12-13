/** Pure rules for GPS trip summaries; no database access, so they are unit-tested directly. */

/** Average speed above this is not plausible for a motorbike trip (train, car on a toll road, plane). */
export const MAX_PLAUSIBLE_AVG_KMH = 110;

export interface OdometerAdd {
  kmAdded: number;
  carryAfter: number;
}

/**
 * Whole km a trip adds to the odometer. Metres below one km are carried to the next trip,
 * so many short trips still add up instead of rounding to zero each time.
 */
export function addTripDistance(carryMeters: number, distanceMeters: number): OdometerAdd {
  const total = Math.max(0, carryMeters) + Math.max(0, distanceMeters);
  return { kmAdded: Math.floor(total / 1000), carryAfter: total % 1000 };
}

/**
 * Average speed over the time actually riding: wall-clock duration minus stops (rest mode).
 * The server never trusts a client average.
 */
export function averageSpeedKmh(distanceMeters: number, durationSeconds: number, restSeconds = 0): number {
  const moving = durationSeconds - Math.max(0, restSeconds);
  if (moving <= 0) return 0;
  return Math.round((distanceMeters / moving) * 3.6 * 10) / 10;
}

/** Server-side flag on top of what the phone flagged (sustained speed seen in the raw fixes). */
export function flagReasonFor(avgKmh: number, clientFlagged: boolean, clientReason?: string | null): string | null {
  if (avgKmh > MAX_PLAUSIBLE_AVG_KMH) return `Kecepatan rata-rata ${avgKmh} km/j tidak wajar untuk motor`;
  if (clientFlagged) return clientReason?.trim() || 'Kecepatan tidak wajar untuk motor';
  return null;
}

/**
 * A deleted trip takes its km back off the odometer only when nothing changed the odometer
 * (or the carried metres) since that trip. Otherwise the km stay: the odometer never goes down.
 */
export function canRevertTrip(
  trip: { odometerAfter: number | null; carryAfter: number | null },
  motorcycle: { currentOdometer: number; tripMetersCarry: number },
): boolean {
  if (trip.odometerAfter == null || trip.carryAfter == null) return false;
  return motorcycle.currentOdometer === trip.odometerAfter && motorcycle.tripMetersCarry === trip.carryAfter;
}

/**
 * Lowest value a speedometer reading may correct the odometer to: GPS km added since the
 * last manual reading may be taken back, but never below a saved service or inspection.
 */
export function odometerCorrectionFloor(currentOdometer: number, tripKmSinceManual: number, highestRecordedOdometer: number): number {
  return Math.max(currentOdometer - Math.max(0, tripKmSinceManual), highestRecordedOdometer, 0);
}

// ---------------------------------------------------------------------------
// Traffic and slopes (read on the phone; rules agreed 2026-12-10)
// ---------------------------------------------------------------------------

/** Share of riding time spent under 15 km/h (incl. short stops) from which a trip is "macet" / "padat". */
export const MACET_SLOW_SHARE = 0.4;
export const PADAT_SLOW_SHARE = 0.2;
/** A riding average under this is "macet" whatever the share. */
export const MACET_AVG_KMH = 15;

/** "Sering macet" is suggested when, over the last [PATTERN_DAYS] days, at least this share of riding
 * time was on "macet" trips, from at least [HEAVY_TRAFFIC_MIN_TRIPS] trips with traffic data. */
export const PATTERN_DAYS = 30;
export const HEAVY_TRAFFIC_SHARE = 0.5;
export const HEAVY_TRAFFIC_MIN_TRIPS = 10;

export type Traffic = 'macet' | 'padat' | 'lancar';

export interface TripRoad {
  distanceMeters: number;
  durationSeconds: number;
  restSeconds: number;
  slowSeconds: number | null;
  stopoverSeconds: number | null;
  uphillMeters?: number | null;
  downhillMeters?: number | null;
  climbMeters?: number | null;
  descentMeters?: number | null;
}

/** Time actually riding: rest mode and roadside stops ("singgah") are left out. */
export function ridingSeconds(t: Pick<TripRoad, 'durationSeconds' | 'restSeconds' | 'stopoverSeconds'>): number {
  return Math.max(0, t.durationSeconds - Math.max(0, t.restSeconds) - Math.max(0, t.stopoverSeconds ?? 0));
}

/** macet / padat / lancar, or null for trips recorded before traffic was read. */
export function trafficLevel(t: TripRoad): Traffic | null {
  if (t.slowSeconds == null) return null;
  const riding = ridingSeconds(t);
  if (riding <= 0) return null;
  const share = Math.min(1, t.slowSeconds / riding);
  const avgKmh = (t.distanceMeters / riding) * 3.6;
  if (share >= MACET_SLOW_SHARE || avgKmh < MACET_AVG_KMH) return 'macet';
  if (share >= PADAT_SLOW_SHARE) return 'padat';
  return 'lancar';
}

export interface RidingPattern {
  days: number;
  trips: number;
  analyzedTrips: number;
  ridingSeconds: Record<Traffic, number>;
  macetShare: number;
  stopCount: number;
  /** Null when no trip had usable heights. */
  uphillMeters: number | null;
  downhillMeters: number | null;
  climbMeters: number | null;
  slopeDistanceMeters: number;
  /** One tap in the app switches the motorcycle to the "Sering macet" profile (the user decides). */
  suggestHeavyTraffic: boolean;
}

/** Riding pattern of one motorcycle from its trips (already limited to the period). */
export function ridingPattern(trips: (TripRoad & { stopCount?: number | null })[], usageProfile: string | null | undefined): RidingPattern {
  const seconds: Record<Traffic, number> = { macet: 0, padat: 0, lancar: 0 };
  let analyzed = 0;
  let stops = 0;
  let uphill = 0, downhill = 0, climb = 0, slopeDistance = 0, withSlopes = 0;
  for (const t of trips) {
    const level = trafficLevel(t);
    if (level) {
      analyzed += 1;
      seconds[level] += ridingSeconds(t);
      stops += t.stopCount ?? 0;
    }
    if (t.uphillMeters != null && t.downhillMeters != null) {
      withSlopes += 1;
      uphill += t.uphillMeters;
      downhill += t.downhillMeters;
      climb += t.climbMeters ?? 0;
      slopeDistance += t.distanceMeters;
    }
  }
  const total = seconds.macet + seconds.padat + seconds.lancar;
  const macetShare = total > 0 ? Math.round((seconds.macet / total) * 100) / 100 : 0;
  return {
    days: PATTERN_DAYS,
    trips: trips.length,
    analyzedTrips: analyzed,
    ridingSeconds: seconds,
    macetShare,
    stopCount: stops,
    uphillMeters: withSlopes ? uphill : null,
    downhillMeters: withSlopes ? downhill : null,
    climbMeters: withSlopes ? climb : null,
    slopeDistanceMeters: slopeDistance,
    suggestHeavyTraffic: (usageProfile ?? 'normal') === 'normal' && analyzed >= HEAVY_TRAFFIC_MIN_TRIPS && macetShare >= HEAVY_TRAFFIC_SHARE,
  };
}
