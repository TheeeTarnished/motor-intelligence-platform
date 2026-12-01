import { BASIC_QUESTIONS, isComponentCompatible } from './basic-questions';

describe('diagnostic question compatibility', () => {
  it('has five basic questions for each of eight components', () => {
    expect(BASIC_QUESTIONS).toHaveLength(40);
    for (const component of ['brakes', 'engine-oil', 'battery', 'tyres', 'chain-gears', 'spark-plug', 'air-filter', 'cooling']) {
      expect(BASIC_QUESTIONS.filter((question) => question.component === component)).toHaveLength(5);
    }
  });

  it('requires known matching drive and cooling types for relevant checks', () => {
    expect(isComponentCompatible('chain-gears', { driveType: 'chain' })).toBe(true);
    expect(isComponentCompatible('chain-gears', { driveType: 'CVT/belt' })).toBe(false);
    expect(isComponentCompatible('chain-gears', {})).toBe(false);
    expect(isComponentCompatible('cooling', { coolingType: 'liquid-cooled' })).toBe(true);
    expect(isComponentCompatible('cooling', { coolingType: 'air-cooled' })).toBe(false);
    expect(isComponentCompatible('cooling', {})).toBe(false);
  });
});
