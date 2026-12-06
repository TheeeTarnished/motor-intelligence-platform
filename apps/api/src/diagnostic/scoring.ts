import { DiagnosticComponent } from './basic-questions';

/**
 * Deterministic scoring for the preliminary check (see docs/diagnostic-scoring.md).
 * Weights: 0 normal, 1 mild, 2 moderate, 3 severe; null = not counted ("tidak tahu", free text).
 * The LLM never decides the percentage or the verdict.
 */
export const SCORING_VERSION = 'scoring-v1';
export const MAX_WEIGHT = 3;
/** Approved 2026-12-01: >=70 good, 30-69 usable but replace soon, <30 replace now. */
export const GOOD_THRESHOLD = 70;
export const REPLACE_NOW_THRESHOLD = 30;
/** Minimum counted basic answers for the symptom score to be called sufficient. */
export const MIN_COUNTED_ANSWERS = 3;

type WeightTable = Record<string, number | null>;

interface BasicWeights {
  weights: WeightTable;
  /** "When was it last serviced?" questions are ignored when a service record exists. */
  serviceRecency?: boolean;
}

const W = (weights: WeightTable, serviceRecency = false): BasicWeights => ({ weights, serviceRecency });
const YN3 = { Tidak: 0, 'Kadang-kadang': 2, Ya: 3 };
const YN2 = { Tidak: 0, 'Kadang-kadang': 1, Ya: 2 };

export const BASIC_ANSWER_WEIGHTS: Record<DiagnosticComponent, Record<number, BasicWeights>> = {
  brakes: {
    1: W({ Normal: 0, 'Terlalu dalam': 2, 'Terlalu keras': 2, Lembek: 3 }),
    2: W(YN3),
    3: W({ 'Tidak ada': 0, Berdecit: 1, Bergesekan: 3, 'Bunyi lainnya': 1 }),
    4: W({ Tidak: 0, 'Kadang-kadang': 1, Ya: 2 }),
    5: W({ 'Kurang dari 1 bulan': 0, '1–6 bulan': 1, 'Lebih dari 6 bulan': 2, 'Tidak ingat': null }, true),
  },
  'engine-oil': {
    1: W({ 'Kurang dari 1 bulan': 0, '1–3 bulan': 1, 'Lebih dari 3 bulan': 2, 'Tidak ingat': null }, true),
    2: W({}, true),
    3: W({ Tidak: 0, Ya: 3, 'Belum pernah diperiksa': null }),
    4: W(YN2),
    5: W(YN2),
  },
  battery: {
    1: W(YN3),
    2: W({ Tidak: 0, Ya: 2, 'Tidak tahu': null }),
    3: W({ Tidak: 0, Ya: 2, 'Tidak tahu': null }),
    4: W(YN2),
    5: W({ 'Kurang dari 6 bulan': 0, '6–12 bulan': 0, 'Lebih dari 1 tahun': 1, 'Tidak ingat': null }, true),
  },
  tyres: {
    1: W({ Normal: 0, 'Mulai gundul': 2, Retak: 3, Benjol: 3 }),
    2: W({ Tidak: 0, Ya: 2, 'Tidak tahu': null }),
    3: W({ Tidak: 0, Ya: 1 }),
    4: W({ Tidak: 0, 'Kadang-kadang': 1, Ya: 3 }),
    5: W({ 'Kurang dari 1 minggu': 0, '1–4 minggu': 0, 'Lebih dari 1 bulan': 1, 'Tidak ingat': null }, true),
  },
  'chain-gears': {
    1: W({ Tidak: 0, Ya: 2, 'Tidak tahu': null }),
    2: W(YN2),
    3: W({ Tidak: 0, Ya: 3, 'Tidak tahu': null }),
    4: W({ Tidak: 0, Ya: 3, 'Belum diperiksa': null }),
    5: W({ 'Kurang dari 1 minggu': 0, '1–4 minggu': 1, 'Lebih dari 1 bulan': 2, 'Tidak ingat': null }, true),
  },
  'spark-plug': {
    1: W(YN2),
    2: W(YN2),
    3: W(YN2),
    4: W(YN2),
    5: W({ 'Kurang dari 6 bulan': 0, '6–12 bulan': 1, 'Lebih dari 1 tahun': 2, 'Tidak ingat': null }, true),
  },
  'air-filter': {
    1: W({ 'Kurang dari 1 bulan': 0, '1–3 bulan': 1, 'Lebih dari 3 bulan': 2, 'Tidak ingat': null }, true),
    2: W({ Jarang: 0, 'Kadang-kadang': 1, Sering: 2 }),
    3: W(YN2),
    4: W({ Tidak: 0, Ya: 2, 'Tidak tahu': null }),
    5: W({ 'Ya, bersih': 0, 'Ya, kotor': 3, 'Belum pernah diperiksa': null }),
  },
  cooling: {
    1: W({ Tidak: 0, Ya: 3, 'Tidak tahu': null }),
    2: W(YN2),
    3: W({ Tidak: 0, Ya: 3, 'Tidak tahu': null }),
    4: W({ Tidak: 0, Ya: 2, 'Belum pernah diperiksa': null }),
    5: W({ 'Kurang dari 6 bulan': 0, '6–12 bulan': 1, 'Lebih dari 1 tahun': 2, 'Tidak ingat': null }, true),
  },
  cvt: {
    1: W(YN2),
    2: W(YN3),
    3: W({ 'Tidak ada': 0, 'Kretek atau pletak': 2, Mendengung: 2, 'Bunyi lainnya': 1 }),
    4: W(YN2),
    5: W({ 'Kurang dari 6 bulan': 0, '6–12 bulan': 1, 'Lebih dari 1 tahun': 2, 'Tidak ingat': null }, true),
  },
  clutch: {
    1: W(YN3),
    2: W(YN3),
    3: W(YN2),
    // Bebek: burnt smell. Kopling: clutch lever feel (CLUTCH_LEVER_QUESTION). One table covers both option sets.
    4: W({ Tidak: 0, Ya: 2, 'Tidak tahu': null, Normal: 0, 'Berat atau keras': 2, 'Seret atau tersendat': 2, 'Terlalu longgar': 1 }),
    5: W({ 'Kurang dari 6 bulan': 0, '6–12 bulan': 1, 'Lebih dari 1 tahun': 2, 'Tidak ingat': null }, true),
  },
};

/** Stored per question in DiagnosticQuestion.scoringJson so a result can always be re-derived. */
export interface QuestionScoring {
  weights: WeightTable;
  serviceRecency?: boolean;
}

export function basicScoring(component: DiagnosticComponent, sequence: number): QuestionScoring {
  const entry = BASIC_ANSWER_WEIGHTS[component]?.[sequence];
  return { weights: entry?.weights ?? {}, serviceRecency: entry?.serviceRecency ?? false };
}

export interface ScoredAnswer {
  scoring: QuestionScoring | null | undefined;
  answerValue: string | null | undefined;
}

export function answerWeight(answer: ScoredAnswer, hasServiceRecord: boolean): number | null {
  const scoring = answer.scoring;
  if (!scoring || !answer.answerValue) return null;
  if (scoring.serviceRecency && hasServiceRecord) return null;
  const weight = scoring.weights[answer.answerValue.trim()];
  return typeof weight === 'number' && weight >= 0 && weight <= MAX_WEIGHT ? weight : null;
}

export function symptomScore(answers: ScoredAnswer[], hasServiceRecord: boolean) {
  const weights = answers.map((answer) => answerWeight(answer, hasServiceRecord)).filter((w): w is number => w != null);
  if (!weights.length) return { percent: null as number | null, counted: 0 };
  const sum = weights.reduce((total, w) => total + w, 0);
  return { percent: Math.round(100 - (sum / (MAX_WEIGHT * weights.length)) * 100), counted: weights.length };
}

/** Approved 2026-12-01: the lower of the two signals wins. */
export function combinedPercent(symptomPercent: number | null, servicePercent: number | null): number | null {
  const values = [symptomPercent, servicePercent].filter((v): v is number => v != null);
  return values.length ? Math.min(...values) : null;
}

export type Verdict = 'good' | 'replace_soon' | 'replace_now' | 'insufficient_data';

export const VERDICT_LABELS: Record<Verdict, string> = {
  good: 'Masih bagus',
  replace_soon: 'Masih bisa dipakai, tapi sudah layak diganti',
  replace_now: 'Harus diganti / diperiksa segera',
  insufficient_data: 'Data belum cukup untuk menilai',
};

export function verdictFor(percent: number | null, safetyWarning: boolean): Verdict {
  if (safetyWarning) return 'replace_now';
  if (percent == null) return 'insufficient_data';
  if (percent >= GOOD_THRESHOLD) return 'good';
  if (percent >= REPLACE_NOW_THRESHOLD) return 'replace_soon';
  return 'replace_now';
}

export const VERDICT_PRIORITY: Record<Verdict, 'normal' | 'moderate' | 'high' | 'urgent'> = {
  good: 'normal',
  replace_soon: 'moderate',
  replace_now: 'high',
  insufficient_data: 'normal',
};
