import { Injectable, ServiceUnavailableException } from '@nestjs/common';
import { AiProvider, AiQuestionRequest } from './ai-provider.interface';

@Injectable()
export class UnconfiguredAiProvider implements AiProvider {
  readonly info = null;

  async nextAction(_request: AiQuestionRequest): Promise<never> {
    throw new ServiceUnavailableException({
      code: 'AI_PROVIDER_NOT_CONFIGURED',
      message: 'AI follow-up analysis is unavailable until an LLM provider is configured.',
    });
  }
}
