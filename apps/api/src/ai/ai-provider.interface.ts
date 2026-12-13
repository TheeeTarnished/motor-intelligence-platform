import { RidingContext } from '../diagnostic/riding-context';

export interface AiQuestionRequest {
  component: { code: string; name: string; category: string };
  motorcycle: { brand: string; model: string; productionYear: number; variant?: string | null };
  questions: Array<{ sequence: number; questionText: string; answerValue?: string | null; answerText?: string | null }>;
  followupCount: number;
  askedQuestions: string[];
  /** Service history known to the backend (never invented by the model). */
  service: { hasServiceRecord: boolean; lastServiceAt?: string | null; servicePercent?: number | null };
  /** How the motorcycle was ridden over the last 30 days (numbers only); null when too few trips. */
  riding: RidingContext | null;
  /** True when no more follow-ups are allowed; the provider must return `complete`. */
  mustComplete: boolean;
}

export interface AiFollowupAction {
  action: 'ask_followup';
  question: string;
  /** Each option carries a symptom weight 0 (normal) .. 3 (severe) used by backend scoring. */
  options: Array<{ label: string; weight: number }>;
  reason?: string;
}

export interface AiCompleteAction {
  action: 'complete';
  explanation: {
    summary: string;
    possibleSymptoms: Array<{ name: string; evidence: string[] }>;
    recommendation: string;
    limitations: string[];
  };
}

export type AiDiagnosticAction = AiFollowupAction | AiCompleteAction;

export interface AiProvider {
  /** Name and model stored on the session for audit, or null when no provider is configured. */
  readonly info: { provider: string; model: string } | null;
  nextAction(request: AiQuestionRequest): Promise<unknown>;
}

export const AI_PROVIDER = Symbol('AI_PROVIDER');
