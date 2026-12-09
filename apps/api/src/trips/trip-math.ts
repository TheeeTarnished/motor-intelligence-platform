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
