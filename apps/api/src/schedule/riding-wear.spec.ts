import { ridingWear, WearTrip } from './riding-wear';

const since = new Date('2026-12-01T00:00:00Z');
// 10 km in 30 minutes of riding.
const trip = (extra: Partial<WearTrip> = {}): WearTrip => ({
  startedAt: new Date('2026-12-05T00:00:00Z'),
  distanceMeters: 10_000, durationSeconds: 1800, restSeconds: 0, stopoverSeconds: 0,
  slowSeconds: 60, uphillMeters: 0, downhillMeters: 0, ...extra,
});
const macet = (extra: Partial<WearTrip> = {}) => trip({ slowSeconds: 900, ...extra });
const padat = () => trip({ slowSeconds: 450 });
const brakes = { intervalKm: 10_000, intervalKmMax: 15_000 }; // x1.5 at most
const oil = { intervalKm: 2000, intervalKmMax: 4000 }; // x2 at most

describe('extra wear from riding', () => {
  it('smooth riding adds nothing', () => {
    expect(ridingWear('brakes', brakes, [trip(), trip()], since, false)).toMatchObject({ extraKm: 0, reasons: [] });
  });

  it('macet adds up to the source spread; padat half of it', () => {
    // 10 km macet on brake pads: 10 x (1.5 - 1) = 5 km extra.
    expect(ridingWear('front-brake-pad', brakes, [macet()], since, false)).toEqual({ extraKm: 5, maxFactor: 1.5, reasons: ['macet'] });
    expect(ridingWear('brakes', brakes, [padat()], since, false).extraKm).toBe(3); // 2.5 rounded
    expect(ridingWear('engine-oil', oil, [macet()], since, false).extraKm).toBe(10);
  });

  it('macet only wears the parts it affects', () => {
    expect(ridingWear('tires', { intervalKm: 15_000, intervalKmMax: 25_000 }, [macet(), macet()], since, false).extraKm).toBe(0);
    expect(ridingWear('chain-gears', { intervalKm: 15_000, intervalKmMax: 25_000 }, [macet()], since, false).extraKm).toBe(0);
  });

  it('uphill wears clutch, CVT, chain and oil; downhill wears brakes', () => {
    const hills = trip({ uphillMeters: 3000, downhillMeters: 2000 });
    expect(ridingWear('v-belt', { intervalKm: 20_000, intervalKmMax: 25_000 }, [hills], since, false)).toMatchObject({ extraKm: 1, reasons: ['tanjakan'] });
    expect(ridingWear('chain-gears', { intervalKm: 15_000, intervalKmMax: 25_000 }, [hills], since, false).extraKm).toBe(2);
    expect(ridingWear('brakes', brakes, [hills], since, false)).toMatchObject({ extraKm: 1, reasons: ['turunan'] });
  });

  it('one km never counts more than the source allows', () => {
    const everything = macet({ uphillMeters: 10_000 });
    expect(ridingWear('engine-oil', oil, [everything], since, false).extraKm).toBe(10); // capped at 10 km x (2 - 1)
  });

  it('nothing extra before the last service, without a spread, or on a heavy-use profile', () => {
    expect(ridingWear('brakes', brakes, [macet({ startedAt: new Date('2026-11-20T00:00:00Z') })], since, false).extraKm).toBe(0);
    expect(ridingWear('cvt', { intervalKm: 8000, intervalKmMax: 8000 }, [macet()], since, false).extraKm).toBe(0);
    expect(ridingWear('brakes', brakes, [macet()], since, true).extraKm).toBe(0);
    expect(ridingWear('brakes', brakes, [macet()], null, false).extraKm).toBe(0);
    expect(ridingWear('brakes', brakes, [trip({ slowSeconds: null })], since, false).extraKm).toBe(0); // old trip, no road data
  });
});
