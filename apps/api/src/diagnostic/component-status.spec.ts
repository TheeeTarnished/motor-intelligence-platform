import { evaluateRecurring } from '../schedule/category-schedule';
import { ComponentInput, ScheduleItem, averageKmPerDay, compareByPriority, evaluateComponent } from './component-status';
import { componentsFromOverview } from './component-status.service';

const now = new Date('2026-12-05T10:00:00Z');
const day = 24 * 60 * 60 * 1000;
const oilRule = { intervalKm: 2000, intervalKmMax: 4000 };

/** Oil schedule from the real schedule maths: last oil change at 10,000 km. */
function oilAt(odometer: number): ScheduleItem {
  const evaluation = evaluateRecurring(oilRule, { performedAt: new Date(now.getTime() - 10 * day), odometerValue: 10000 }, odometer, false, now);
  return { ...evaluation, task: 'replace', taskLabel: 'Ganti', interval: { kmMin: 2000 } };
}

const input = (over: Partial<ComponentInput>): ComponentInput => ({
  name: 'Oli mesin', schedules: [], missingFacts: [], asNeeded: false, inspection: null, services: [],
  currentOdometer: 10000, kmPerDay: null, now, ...over,
});

const inspection = (over: Partial<NonNullable<ComponentInput['inspection']>> = {}) => ({
  sessionId: 's', completedAt: new Date(now.getTime() - 2 * day), odometerValue: 11000,
  symptomPercent: 80, safetyWarning: false, recommendation: 'Dari jawaban Anda: ...', ...over,
});

describe('component status', () => {
  it('follows the odometer: good, then near the schedule, then due, then overdue', () => {
    expect(evaluateComponent(input({ schedules: [oilAt(10500)], currentOdometer: 10500 })).status).toBe('good');
    expect(evaluateComponent(input({ schedules: [oilAt(11700)], currentOdometer: 11700 })).status).toBe('soon');
    expect(evaluateComponent(input({ schedules: [oilAt(12500)], currentOdometer: 12500 })).status).toBe('check');
    const overdue = evaluateComponent(input({ schedules: [oilAt(14100)], currentOdometer: 14100 }));
    expect([overdue.status, overdue.priority]).toEqual(['overdue', 2]);
  });

  it('shows the interval left without calling it a condition when there is no inspection', () => {
    const result = evaluateComponent(input({ schedules: [oilAt(12400)], currentOdometer: 12400 }));
    expect(result.intervalPercent).toBe(40);
    expect(result.conditionPercent).toBeNull();
  });

  it('takes the lower of the saved symptom score and the interval left', () => {
    const result = evaluateComponent(input({ schedules: [oilAt(12400)], currentOdometer: 12400, inspection: inspection({ symptomPercent: 80 }) }));
    expect(result.conditionPercent).toBe(40);
    expect(result.status).toBe('check');
    expect(result.conditionBasis).toContain('skor gejala 80%');
    expect(result.conditionBasis).toContain('sisa interval servis 40%');
  });

  it('puts a low or unsafe inspection first as "Perlu Diganti"', () => {
    expect(evaluateComponent(input({ inspection: inspection({ symptomPercent: 20 }) })).status).toBe('replace');
    const unsafe = evaluateComponent(input({ inspection: inspection({ symptomPercent: 90, safetyWarning: true }) }));
    expect([unsafe.status, unsafe.priority]).toEqual(['replace', 1]);
  });

  it('drops an inspection once the part is serviced after it, and keeps an older backfilled service from doing so', () => {
    const later = { performedAt: new Date(now.getTime() - day), createdAt: new Date(now.getTime() - day) };
    const stale = evaluateComponent(input({ inspection: inspection({ symptomPercent: 20 }), services: [later] }));
    expect(stale.conditionPercent).toBeNull();
    expect(stale.inspection?.stale).toBe(true);
    const backfilled = { performedAt: new Date(now.getTime() - 300 * day), createdAt: new Date(now.getTime() - day) };
    expect(evaluateComponent(input({ inspection: inspection({ symptomPercent: 20 }), services: [backfilled] })).status).toBe('replace');
  });

  it('asks for a re-check of a rule-less component after 30 days or 1,000 km without lowering the score (N4)', () => {
    const old = evaluateComponent(input({ inspection: inspection({ completedAt: new Date(now.getTime() - 31 * day) }) }));
    expect([old.status, old.conditionPercent, old.inspection?.recheck]).toEqual(['check', 80, true]);
    const far = evaluateComponent(input({ currentOdometer: 12100, inspection: inspection() }));
    expect(far.status).toBe('check');
    expect(evaluateComponent(input({ currentOdometer: 11500, inspection: inspection() })).status).toBe('good');
  });

  it('never shows a number for a component without rules or inspection', () => {
    const result = evaluateComponent(input({}));
    expect([result.status, result.conditionPercent, result.intervalPercent]).toEqual(['unchecked', null, null]);
    expect(evaluateComponent(input({ asNeeded: true })).status).toBe('as_needed');
    expect(evaluateComponent(input({ missingFacts: ['jenis rem belakang'] })).status).toBe('no_data');
  });

  it('asks for the last service when the rule has no baseline yet', () => {
    const unknown: ScheduleItem = { ...evaluateRecurring(oilRule, null, 1000, false, now), task: 'replace', taskLabel: 'Ganti', interval: { kmMin: 2000 } };
    const result = evaluateComponent(input({ schedules: [unknown] }));
    expect(result.status).toBe('no_data');
    expect(result.recommendation).toContain('Catat kapan terakhir');
  });

  it('estimates days only from an average km per day over at least 7 days', () => {
    const logs = (span: number) => [
      { odometerValue: 10000, recordedAt: new Date(now.getTime() - span * day) },
      { odometerValue: 10000 + 20 * span, recordedAt: now },
    ];
    expect(averageKmPerDay(logs(6))).toBeNull();
    expect(averageKmPerDay(logs(7))).toBe(20);
    expect(averageKmPerDay(logs(20).slice(0, 1))).toBeNull();
    const result = evaluateComponent(input({ schedules: [oilAt(11000)], currentOdometer: 11000, kmPerDay: 20 }));
    expect(result.remainingKm).toBe(1000);
    expect(result.estimateDays).toBe(50);
    expect(result.estimateMissing).toBeNull();
    const noHistory = evaluateComponent(input({ schedules: [oilAt(11000)], currentOdometer: 11000 }));
    expect(noHistory.estimateDays).toBeNull();
    expect(noHistory.estimateMissing).toContain('7 hari');
  });

  it('orders Beranda by priority, then by the lower number', () => {
    const rows = [
      { name: 'Busi', priority: 4, conditionPercent: null, intervalPercent: 15 },
      { name: 'Aki', priority: null, conditionPercent: 90, intervalPercent: null },
      { name: 'Rem', priority: 1, conditionPercent: 25, intervalPercent: null },
      { name: 'Oli', priority: 3, conditionPercent: 60, intervalPercent: 60 },
      { name: 'Ban', priority: 3, conditionPercent: 45, intervalPercent: null },
    ].sort(compareByPriority);
    expect(rows.map((r) => r.name)).toEqual(['Rem', 'Ban', 'Oli', 'Busi', 'Aki']);
  });

  it('groups schedule, note and symptom entries per component once', () => {
    const component = { id: 'c1', code: 'brakes', name: 'Sistem rem', group: 'Rem' };
    const list = componentsFromOverview({
      schedules: [{ component, task: 'inspect' }, { component, task: 'replace' }],
      notes: [{ component: { id: 'c2', code: 'clutch-fluid', name: 'Minyak kopling' } }],
      symptomChecks: [{ component }],
    });
    expect(list.map((c) => [c.code, c.schedules.length, c.symptomChecks.length])).toEqual([['brakes', 2, 1], ['clutch-fluid', 0, 0]]);
  });
});
