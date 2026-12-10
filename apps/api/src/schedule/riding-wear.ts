/**
 * Extra wear from how the motorcycle is ridden (decision A, 2026-12-11; sources in
 * docs/data/keausan-pola-berkendara.md). Pure rules, unit-tested directly.
 *
 * - Km on smooth roads count once (x1) for every part.
 * - Km in "macet" traffic, and metres on uphill / downhill stretches, count more, but only for the
 *   parts those conditions wear (lists below).
 * - How much more is never guessed: the most a km can count is the rule's own interval spread from the
 *   manufacturer source, normal interval / heavy-use interval (intervalKmMax / intervalKm). "Padat"
 *   traffic counts half of that. A part without a spread (e.g. 8000-8000) gets no extra wear.
 * - With a heavy-use usage profile the schedule already uses the heavy-use interval, so no extra is added.
 * - Only GPS trips with road data can tell how a km was ridden; other km count once.
 */
import { trafficLevel, TripRoad } from '../trips/trip-math';

/** Parts worn faster in stop-and-go traffic: brakes, clutch / CVT (half-clutch, gas-brake), engine oil (heat at low speed). */
export const MACET_WEAR = ['engine-oil', 'brakes', 'front-brake-pad', 'rear-brake-pad', 'clutch', 'cvt', 'v-belt', 'cvt-roller-slider', 'cvt-clutch-shoe'];
/** Parts worn faster climbing: clutch / CVT and drive chain under heavy pulling, engine oil under load. */
export const UPHILL_WEAR = ['engine-oil', 'clutch', 'cvt', 'v-belt', 'cvt-roller-slider', 'cvt-clutch-shoe', 'chain-gears'];
/** Parts worn faster going downhill: brakes. */
export const DOWNHILL_WEAR = ['brakes', 'front-brake-pad', 'rear-brake-pad'];

export type WearReason = 'macet' | 'padat' | 'tanjakan' | 'turunan';

export const WEAR_REASON_LABELS: Record<WearReason, string> = {
  macet: 'macet',
  padat: 'jalan padat',
  tanjakan: 'tanjakan',
  turunan: 'turunan',
};

export interface WearTrip extends TripRoad {
  startedAt: Date;
}

export interface RidingWear {
  /** Km added on top of the odometer for this part. */
  extraKm: number;
  /** The most one km can count for this part (x1 = no extra wear). */
  maxFactor: number;
  reasons: WearReason[];
}

const NONE: RidingWear = { extraKm: 0, maxFactor: 1, reasons: [] };

export function ridingWear(
  componentCode: string | null | undefined,
  rule: { intervalKm?: number | null; intervalKmMax?: number | null },
  trips: WearTrip[],
  since: Date | null,
  heavyUse: boolean,
): RidingWear {
  if (!componentCode || !since || heavyUse) return NONE;
  const min = rule.intervalKm ?? 0;
  const max = rule.intervalKmMax ?? min;
  if (min <= 0 || max <= min) return NONE;
  const maxFactor = max / min;
  const spare = maxFactor - 1;
  const byTraffic = MACET_WEAR.includes(componentCode);
  const byUphill = UPHILL_WEAR.includes(componentCode);
  const byDownhill = DOWNHILL_WEAR.includes(componentCode);
  if (!byTraffic && !byUphill && !byDownhill) return { ...NONE, maxFactor: Math.round(maxFactor * 100) / 100 };

  let extraMeters = 0;
  const reasons = new Set<WearReason>();
  for (const trip of trips) {
    if (trip.startedAt < since) continue;
    let extra = 0;
    if (byTraffic) {
      const level = trafficLevel(trip);
      const share = level === 'macet' ? 1 : level === 'padat' ? 0.5 : 0;
      if (share > 0) {
        extra += trip.distanceMeters * spare * share;
        reasons.add(level as WearReason);
      }
    }
    if (byUphill && (trip.uphillMeters ?? 0) > 0) {
      extra += (trip.uphillMeters ?? 0) * spare;
      reasons.add('tanjakan');
    }
    if (byDownhill && (trip.downhillMeters ?? 0) > 0) {
      extra += (trip.downhillMeters ?? 0) * spare;
      reasons.add('turunan');
    }
    // One km never counts more than the source allows, however many conditions meet on it.
    extraMeters += Math.min(extra, trip.distanceMeters * spare);
  }
  const extraKm = Math.round(extraMeters / 1000);
  return { extraKm, maxFactor: Math.round(maxFactor * 100) / 100, reasons: extraKm > 0 ? [...reasons] : [] };
}
