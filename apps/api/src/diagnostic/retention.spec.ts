import { expiredUnsavedWhere, unsavedDiagnosticCutoff } from './retention';

describe('diagnostic retention', () => {
  it('cuts off six months back', () => {
    expect(unsavedDiagnosticCutoff(new Date('2026-12-07T05:00:00Z')).toISOString()).toBe('2026-06-07T05:00:00.000Z');
  });

  it('never selects saved inspections', () => {
    const where = expiredUnsavedWhere(new Date('2026-12-07T05:00:00Z'));
    expect(where.status).toEqual({ not: 'saved' });
    expect(where.startedAt.lt.toISOString()).toBe('2026-06-07T05:00:00.000Z');
  });
});
