import { BASIC_QUESTIONS, identifyDiagnosticComponent, isComponentCompatible, questionsFor } from './basic-questions';

describe('diagnostic question compatibility', () => {
  it('has five basic questions for each of ten question sets', () => {
    expect(BASIC_QUESTIONS).toHaveLength(50);
    for (const component of ['brakes', 'engine-oil', 'battery', 'tyres', 'chain-gears', 'spark-plug', 'air-filter', 'cooling', 'cvt', 'clutch']) {
      expect(BASIC_QUESTIONS.filter((question) => question.component === component)).toHaveLength(5);
    }
  });

  it('maps components by exact code, so oils and brake fluid never get the engine-oil or brake-pad questions', () => {
    expect(identifyDiagnosticComponent({ code: 'engine-oil' })).toBe('engine-oil');
    expect(identifyDiagnosticComponent({ code: 'final-drive-oil' })).toBeNull();
    expect(identifyDiagnosticComponent({ code: 'front-fork-oil' })).toBeNull();
    expect(identifyDiagnosticComponent({ code: 'oil-strainer' })).toBeNull();
    expect(identifyDiagnosticComponent({ code: 'brake-fluid' })).toBeNull();
    expect(identifyDiagnosticComponent({ code: 'front-brake-pad' })).toBe('brakes');
    expect(identifyDiagnosticComponent({ code: 'tires' })).toBe('tyres');
    expect(identifyDiagnosticComponent({ code: 'v-belt' })).toBe('cvt');
    expect(identifyDiagnosticComponent({ code: 'clutch-cable' })).toBe('clutch');
    expect(identifyDiagnosticComponent({ code: 'clutch-fluid' })).toBeNull();
  });

  it('words brake questions for the front or rear pad', () => {
    const front = questionsFor('brakes', 'front-brake-pad').map((q) => q.questionText);
    expect(front[0]).toContain('tuas rem depan');
    expect(front[4]).toContain('kampas rem depan');
    const rear = questionsFor('brakes', 'rear-brake-pad').map((q) => q.questionText);
    expect(rear[0]).toContain('pedal rem belakang');
    expect(questionsFor('brakes', 'brakes')[0].questionText).toBe(BASIC_QUESTIONS[0].questionText);
  });

  it('asks about the clutch lever only on a hand-clutch motorcycle', () => {
    expect(questionsFor('clutch', 'clutch', 'manual_clutch')[3].questionText).toContain('tuas kopling');
    expect(questionsFor('clutch', 'clutch', 'manual_non_clutch')[3].questionText).toContain('bau gosong');
  });

  it('requires known matching drive and cooling types for relevant checks', () => {
    expect(isComponentCompatible('chain-gears', { driveType: 'chain' })).toBe(true);
    expect(isComponentCompatible('chain-gears', { driveType: 'CVT/belt' })).toBe(false);
    expect(isComponentCompatible('chain-gears', {})).toBe(false);
    expect(isComponentCompatible('chain-gears', { category: 'manual_clutch' })).toBe(true);
    expect(isComponentCompatible('chain-gears', { category: 'manual', driveType: 'chain' })).toBe(true);
    expect(isComponentCompatible('cooling', { coolingType: 'liquid-cooled' })).toBe(true);
    expect(isComponentCompatible('cooling', { coolingType: 'air-cooled' })).toBe(false);
    expect(isComponentCompatible('cooling', {})).toBe(false);
  });

  it('keeps CVT questions to matic and clutch questions to manual categories', () => {
    expect(isComponentCompatible('cvt', { category: 'matic' })).toBe(true);
    expect(isComponentCompatible('cvt', { category: 'manual_clutch' })).toBe(false);
    expect(isComponentCompatible('clutch', { category: 'manual_non_clutch' })).toBe(true);
    expect(isComponentCompatible('clutch', { category: 'matic' })).toBe(false);
  });
});
