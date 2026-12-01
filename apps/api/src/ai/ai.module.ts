import { Logger, Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { AI_PROVIDER, AiProvider } from './ai-provider.interface';
import { AiService } from './ai.service';
import { ClaudeAiProvider } from './claude-ai.provider';
import { UnconfiguredAiProvider } from './unconfigured-ai.provider';

/** LLM_PROVIDER=anthropic with LLM_API_KEY enables Claude; otherwise diagnostics run without AI. */
export function createAiProvider(config: ConfigService): AiProvider {
  const provider = config.get<string>('LLM_PROVIDER')?.trim().toLowerCase();
  const apiKey = config.get<string>('LLM_API_KEY')?.trim();
  if ((provider === 'anthropic' || provider === 'claude') && apiKey) {
    const timeout = Number(config.get<string>('LLM_TIMEOUT_MS'));
    const claude = new ClaudeAiProvider({
      apiKey,
      model: config.get<string>('LLM_MODEL'),
      timeoutMs: Number.isFinite(timeout) && timeout > 0 ? timeout : undefined,
    });
    new Logger('AiModule').log(`LLM provider enabled: anthropic (${claude.info.model})`);
    return claude;
  }
  return new UnconfiguredAiProvider();
}

@Module({
  providers: [
    AiService,
    { provide: AI_PROVIDER, useFactory: createAiProvider, inject: [ConfigService] },
  ],
  exports: [AiService, AI_PROVIDER],
})
export class AiModule {}
