import { ridingContext } from './riding-context';

const trip = (slowSeconds: number | null, extra: Record<string, number> = {}) => ({
  distanceMeters: 10_000, durationSeconds: 1800, restSeconds: 0, stopoverSeconds: 0, slowSeconds, stopCount: 5, ...extra,
});

describe('riding context for a diagnosis', () => {
  it('needs at least 3 trips with road data', () => {
    expect(ridingContext([trip(900), trip(900), trip(null)], null)).toBeNull();
  });

  it('summarises traffic, stops, slopes and km per day as plain numbers', () => {
    const context = ridingContext([trip(900), trip(900), trip(60, { uphillMeters: 3000, downhillMeters: 1500 })], { extraKm: 12, reasons: ['macet', 'turunan'] });
    expect(context).toEqual({
      days: 30, trips: 3, kmPerDay: 1,
      lancarPercent: 33, padatPercent: 0, macetPercent: 67,
      shortStopsPer10Km: 5,
      uphillKm: 3, downhillKm: 1.5,
      partExtraKm: 12, partWearReasons: ['macet', 'turunan'],
    });
  });
});
