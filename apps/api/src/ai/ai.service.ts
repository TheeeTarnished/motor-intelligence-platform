import { Inject, Injectable } from '@nestjs/common';
import { AI_PROVIDER, AiDiagnosticAction, AiProvider, AiQuestionRequest } from './ai-provider.interface';
import { z } from 'zod';

export const MAX_FOLLOWUPS = 5;

const followupSchema = z.object({
  action: z.literal('ask_followup'),
  question: z.string().trim().min(1).max(500),
  options: z.array(z.object({
    label: z.string().trim().min(1).max(200),
    weight: z.number().int().min(0).max(3),
  }).strict()).min(2).max(6),
  reason: z.string().max(500).optional(),
}).strict();

const completeSchema = z.object({
  action: z.literal('complete'),
  explanation: z.object({
    summary: z.string().trim().min(1).max(2000),
    possibleSymptoms: z.array(z.object({ name: z.string().min(1).max(200), evidence: z.array(z.string().max(500)).max(20) }).strict()).max(10),
    recommendation: z.string().trim().min(1).max(2000),
    limitations: z.array(z.string().max(500)).max(20),
  }).strict(),
}).strict();

@Injectable()
export class AiService {
  constructor(@Inject(AI_PROVIDER) private readonly provider: AiProvider) {}

  get info() { return this.provider.info; }

  /** Validates the provider output; anything off-contract throws and the caller falls back to deterministic scoring. */
  async nextAction(request: AiQuestionRequest): Promise<AiDiagnosticAction> {
    const result = await this.provider.nextAction(request);
    const action = z.union([followupSchema, completeSchema]).parse(result) as AiDiagnosticAction;
    if (action.action === 'ask_followup') {
      if (request.mustComplete || request.followupCount >= MAX_FOLLOWUPS) throw new Error('AI provider exceeded maximum follow-up count');
      const questionKey = action.question.trim().toLowerCase();
      if (request.askedQuestions.some((question) => question.trim().toLowerCase() === questionKey)) {
        throw new Error('AI provider repeated an existing question');
      }
      const labels = action.options.map((option) => option.label.trim().toLowerCase());
      if (new Set(labels).size !== labels.length) throw new Error('AI provider returned duplicate options');
    }
    return action;
  }
}
