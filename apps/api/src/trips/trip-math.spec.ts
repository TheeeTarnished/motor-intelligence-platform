import { addTripDistance, averageSpeedKmh, canRevertTrip, flagReasonFor, odometerCorrectionFloor } from './trip-math';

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
