import { ConfigService } from '@nestjs/config';
import { AiService } from '../ai/ai.service';
import { createAiProvider } from '../ai/ai.module';
import { ClaudeAiProvider, toAction } from '../ai/claude-ai.provider';
import { UnconfiguredAiProvider } from '../ai/unconfigured-ai.provider';
import { BASIC_QUESTIONS, CLUTCH_LEVER_QUESTION } from './basic-questions';
import { answerWeight, basicScoring, combinedPercent, symptomScore, verdictFor } from './scoring';

describe('diagnostic scoring', () => {
  it('has a weight entry (number or null) for every option of every choice question', () => {
    for (const question of [...BASIC_QUESTIONS, CLUTCH_LEVER_QUESTION].filter((q) => q.questionType === 'single_choice')) {
      const { weights } = basicScoring(question.component, question.sequence);
      for (const option of question.options) {
        expect({ q: `${question.component}#${question.sequence}`, option, defined: option in weights })
          .toEqual({ q: `${question.component}#${question.sequence}`, option, defined: true });
      }
    }
  });

  it('scores 0..3 weights to a percentage and skips unknown answers', () => {
    const scoring = { weights: { Tidak: 0, Ya: 3, 'Tidak tahu': null } };
    expect(symptomScore([
      { scoring, answerValue: 'Tidak' },
      { scoring, answerValue: 'Ya' },
      { scoring, answerValue: 'Tidak tahu' },
    ], false)).toEqual({ percent: 50, counted: 2 });
    expect(symptomScore([{ scoring, answerValue: 'Tidak tahu' }], false)).toEqual({ percent: null, counted: 0 });
  });

  it('ignores "when was it last serviced" answers when a service record exists', () => {
    const scoring = { weights: { 'Lebih dari 3 bulan': 2 }, serviceRecency: true };
    expect(answerWeight({ scoring, answerValue: 'Lebih dari 3 bulan' }, false)).toBe(2);
    expect(answerWeight({ scoring, answerValue: 'Lebih dari 3 bulan' }, true)).toBeNull();
  });

  it('combines by taking the lower signal and maps 70/30 thresholds to verdicts', () => {
    expect(combinedPercent(80, 40)).toBe(40);
    expect(combinedPercent(80, null)).toBe(80);
    expect(combinedPercent(null, null)).toBeNull();
    expect(verdictFor(70, false)).toBe('good');
    expect(verdictFor(69, false)).toBe('replace_soon');
    expect(verdictFor(30, false)).toBe('replace_soon');
    expect(verdictFor(29, false)).toBe('replace_now');
    expect(verdictFor(95, true)).toBe('replace_now');
    expect(verdictFor(null, false)).toBe('insufficient_data');
  });
});

describe('AI provider contract', () => {
  const request = {
    component: { code: 'engine-oil', name: 'Oli mesin', category: 'engine' },
    motorcycle: { brand: 'Honda', model: 'Vario', productionYear: 2024 },
    questions: [], followupCount: 0, askedQuestions: ['Apakah mesin kasar?'],
    service: { hasServiceRecord: false }, riding: null, mustComplete: false,
  };
  const serviceWith = (output: unknown) => new AiService({ info: { provider: 't', model: 't' }, nextAction: async () => output });

  it('accepts a weighted follow-up and rejects unweighted, repeated, or over-limit ones', async () => {
    const followup = { action: 'ask_followup', question: 'Apakah keluar asap dari knalpot?', options: [{ label: 'Tidak', weight: 0 }, { label: 'Ya, putih', weight: 3 }] };
    await expect(serviceWith(followup).nextAction(request)).resolves.toEqual(followup);
    await expect(serviceWith({ ...followup, options: [{ label: 'Ya', weight: 5 }, { label: 'Tidak', weight: 0 }] }).nextAction(request)).rejects.toThrow();
    await expect(serviceWith({ ...followup, question: 'apakah mesin kasar?' }).nextAction(request)).rejects.toThrow('repeated');
    await expect(serviceWith(followup).nextAction({ ...request, mustComplete: true })).rejects.toThrow('maximum');
  });

  it('maps the flat structured output to actions', () => {
    const base = { question: '', options: [], reason: '', summary: 'S', possibleSymptoms: [], recommendation: 'R', limitations: [] };
    expect(toAction({ ...base, action: 'complete' })).toEqual({ action: 'complete', explanation: { summary: 'S', possibleSymptoms: [], recommendation: 'R', limitations: [] } });
    expect(toAction({ ...base, action: 'ask_followup', question: 'Q', options: [{ label: 'A', weight: 1 }] }))
      .toEqual({ action: 'ask_followup', question: 'Q', options: [{ label: 'A', weight: 1 }] });
  });

  it('enables Claude only when provider and API key are configured', () => {
    const config = (values: Record<string, string>) => ({ get: (key: string) => values[key] }) as unknown as ConfigService;
    expect(createAiProvider(config({}))).toBeInstanceOf(UnconfiguredAiProvider);
    expect(createAiProvider(config({ LLM_PROVIDER: 'anthropic' }))).toBeInstanceOf(UnconfiguredAiProvider);
    const claude = createAiProvider(config({ LLM_PROVIDER: 'anthropic', LLM_API_KEY: 'test-key-not-real' }));
    expect(claude).toBeInstanceOf(ClaudeAiProvider);
    expect(claude.info).toEqual({ provider: 'anthropic', model: 'claude-opus-5-5' });
    expect(createAiProvider(config({ LLM_PROVIDER: 'anthropic', LLM_API_KEY: 'k', LLM_MODEL: 'claude-haiku-5-5' })).info?.model).toBe('claude-haiku-5-5');
  });
});
