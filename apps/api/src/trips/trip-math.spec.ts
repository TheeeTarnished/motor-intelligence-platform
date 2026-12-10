import { addTripDistance, averageSpeedKmh, canRevertTrip, flagReasonFor, odometerCorrectionFloor, ridingPattern, ridingSeconds, trafficLevel } from './trip-math';

describe('trip odometer math', () => {
  it('adds whole km and carries the remaining metres', () => {
    expect(addTripDistance(0, 12_345)).toEqual({ kmAdded: 12, carryAfter: 345 });
  });

  it('short trips add up through the carry instead of rounding to zero', () => {
    let carry = 0;
    let km = 0;
    for (let i = 0; i < 5; i += 1) {
      const add = addTripDistance(carry, 400);
      km += add.kmAdded;
      carry = add.carryAfter;
    }
    expect({ km, carry }).toEqual({ km: 2, carry: 0 });
  });

  it('computes average speed from distance and duration', () => {
    expect(averageSpeedKmh(10_000, 1_200)).toBe(30);
    expect(averageSpeedKmh(500, 0)).toBe(0);
    // 10 km in 30 min with a 10 min stop: 30 km/h over the 20 min of riding.
    expect(averageSpeedKmh(10_000, 1_800, 600)).toBe(30);
  });

  it('flags averages that are not plausible for a motorbike, and keeps the phone flag', () => {
    expect(flagReasonFor(140, false)).toMatch(/tidak wajar/);
    expect(flagReasonFor(40, true, 'Di atas 150 km/j selama 45 detik')).toBe('Di atas 150 km/j selama 45 detik');
    expect(flagReasonFor(40, false)).toBeNull();
  });

  it('reverts a deleted trip only when the odometer did not change since', () => {
    const trip = { odometerAfter: 1012, carryAfter: 345 };
    expect(canRevertTrip(trip, { currentOdometer: 1012, tripMetersCarry: 345 })).toBe(true);
    expect(canRevertTrip(trip, { currentOdometer: 1020, tripMetersCarry: 345 })).toBe(false);
    expect(canRevertTrip(trip, { currentOdometer: 1012, tripMetersCarry: 0 })).toBe(false);
    expect(canRevertTrip({ odometerAfter: null, carryAfter: null }, { currentOdometer: 1012, tripMetersCarry: 345 })).toBe(false);
  });

  it('a speedometer reading may take back GPS km but never go below a saved record', () => {
    expect(odometerCorrectionFloor(1050, 50, 900)).toBe(1000);
    expect(odometerCorrectionFloor(1050, 50, 1020)).toBe(1020);
    expect(odometerCorrectionFloor(1050, 0, 0)).toBe(1050);
  });
});

describe('traffic and slopes', () => {
  // 30 minutes riding, 10 km (20 km/h average) unless changed.
  const trip = (slowSeconds: number | null, extra: Record<string, number> = {}) => ({
    distanceMeters: 10_000, durationSeconds: 1800, restSeconds: 0, stopoverSeconds: 0, slowSeconds, ...extra,
  });

  it('labels a trip by the share of riding time under 15 km/h', () => {
    expect(trafficLevel(trip(5 * 60))).toBe('lancar');
    expect(trafficLevel(trip(9 * 60))).toBe('padat');
    expect(trafficLevel(trip(12 * 60))).toBe('macet');
    expect(trafficLevel(trip(null))).toBeNull();
  });

  it('a slow riding average is macet whatever the share', () => {
    expect(trafficLevel(trip(0, { distanceMeters: 6000 }))).toBe('macet'); // 12 km/h
  });

  it('roadside stops and rest are not riding time, so stopping at a shop is not traffic', () => {
    // 10 of the 30 minutes at a warung: 20 minutes riding, 5 slow = 25% -> padat, not macet.
    const t = trip(5 * 60, { stopoverSeconds: 600 });
    expect(ridingSeconds(t)).toBe(1200);
    expect(trafficLevel(t)).toBe('padat');
    expect(averageSpeedKmh(10_000, 1800, 600)).toBe(30);
  });

  it('suggests "Sering macet" only from 10 trips with half the riding time macet, and only on the normal profile', () => {
    const jams = Array.from({ length: 6 }, () => trip(15 * 60));
    const clear = Array.from({ length: 4 }, () => trip(60, { uphillMeters: 400, downhillMeters: 300, climbMeters: 25 }));
    const pattern = ridingPattern([...jams, ...clear], 'normal');
    expect(pattern.analyzedTrips).toBe(10);
    expect(pattern.macetShare).toBe(0.6);
    expect(pattern.suggestHeavyTraffic).toBe(true);
    expect(pattern.uphillMeters).toBe(1600);
    expect(pattern.slopeDistanceMeters).toBe(40_000);
    expect(ridingPattern([...jams, ...clear], 'heavy_traffic').suggestHeavyTraffic).toBe(false);
    expect(ridingPattern([...jams, ...clear], 'flood').suggestHeavyTraffic).toBe(false);
    expect(ridingPattern(jams.slice(0, 5), 'normal').suggestHeavyTraffic).toBe(false); // too few trips
    expect(ridingPattern([trip(null)], 'normal')).toMatchObject({ trips: 1, analyzedTrips: 0, uphillMeters: null });
  });
});
