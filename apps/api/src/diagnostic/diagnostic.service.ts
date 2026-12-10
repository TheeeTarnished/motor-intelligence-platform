import { BadRequestException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../common/prisma.service';
import { AiService, MAX_FOLLOWUPS } from '../ai/ai.service';
import { AiCompleteAction, AiQuestionRequest } from '../ai/ai-provider.interface';
import { PROMPT_VERSION } from '../ai/claude-ai.provider';
import { ScheduleService } from '../schedule/schedule.service';
import { AnswerDiagnosticDto, StartDiagnosticDto } from './diagnostic.dto';
import { PATTERN_DAYS } from '../trips/trip-math';
import { RidingContext, ridingContext } from './riding-context';
import { identifyDiagnosticComponent, isComponentCompatible, questionsFor } from './basic-questions';
import { SAVED_STATUS, componentsFromOverview } from './component-status.service';
import {
  MIN_COUNTED_ANSWERS, QuestionScoring, SCORING_VERSION, VERDICT_LABELS, VERDICT_PRIORITY, Verdict,
  answerWeight, basicScoring, combinedPercent, symptomScore, verdictFor,
} from './scoring';

const sessionInclude = {
  questions: { orderBy: { sequence: 'asc' as const }, include: { answers: true } },
  result: true,
  component: true,
};

interface ServiceContext {
  hasServiceRecord: boolean;
  lastServiceAt: Date | null;
  servicePercent: number | null;
  riding: RidingContext | null;
}

const DISCLAIMER = 'Pemeriksaan awal berdasarkan jawaban pengguna, bukan diagnosis mekanik. Pastikan kondisi komponen ke mekanik.';

const DEFAULT_RECOMMENDATION: Record<Verdict, string> = {
  good: 'Komponen tampak dalam kondisi baik. Lanjutkan perawatan rutin sesuai buku pedoman.',
  replace_soon: 'Komponen masih bisa dipakai, tetapi sebaiknya segera dijadwalkan untuk diperiksa dan diganti dalam waktu dekat.',
  replace_now: 'Segera periksakan ke bengkel dan ganti komponen bila mekanik mengonfirmasi kerusakan.',
  insufficient_data: 'Jawaban belum cukup untuk menilai kondisi. Catat servis terakhir komponen ini atau ulangi pemeriksaan dengan jawaban yang lebih lengkap.',
};

@Injectable()
export class DiagnosticService {
  private readonly logger = new Logger(DiagnosticService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly ai: AiService,
    private readonly schedules: ScheduleService,
  ) {}

  async start(userId: string, dto: StartDiagnosticDto) {
    const db = this.prisma.db;
    const motorcycle = await db.motorcycle.findFirst({ where: { id: dto.motorcycleId, ownerId: userId } });
    if (!motorcycle) throw new NotFoundException({ code: 'MOTORCYCLE_NOT_FOUND', message: 'Motorcycle not found' });
    const component = await db.component.findFirst({ where: { id: dto.componentId, isActive: true } });
    if (!component) throw new NotFoundException({ code: 'COMPONENT_NOT_FOUND', message: 'Component not found' });
    const key = identifyDiagnosticComponent(component);
    if (!key) throw new BadRequestException({ code: 'UNSUPPORTED_COMPONENT', message: 'No diagnostic questionnaire is defined for this component' });
    if (!(await this.appliesTo(userId, motorcycle, component.id, key))) {
      throw new BadRequestException({ code: 'INCOMPATIBLE_COMPONENT', message: 'This diagnostic component is not applicable to the motorcycle profile' });
    }
    const definitions = questionsFor(key, component.code, motorcycle.category);
    const session = await db.diagnosticSession.create({
      data: {
        userId, motorcycleId: motorcycle.id, componentId: component.id,
        status: 'in_progress', startedAt: new Date(), promptVersion: 'basic-questions-v2',
        odometerValue: motorcycle.currentOdometer ?? null,
        questions: { create: definitions.map((question) => ({
          sequence: question.sequence, questionType: question.questionType,
          questionText: question.questionText, optionsJson: question.options,
          scoringJson: basicScoring(key, question.sequence) as any,
          generatedBy: 'system',
        })) },
      }, include: sessionInclude,
    });
    return { ...this.withNextQuestion(session), llmAvailable: !!this.ai.info };
  }

  /**
   * When the motorcycle's category data lists its components, only those can be inspected (so a matic never gets
   * clutch questions). Otherwise the motorcycle profile decides.
   */
  private async appliesTo(userId: string, motorcycle: any, componentId: string, key: ReturnType<typeof identifyDiagnosticComponent> & string) {
    try {
      const overview: any = await this.schedules.listForMotorcycle(userId, motorcycle.id);
      if (overview.reliable) return componentsFromOverview(overview).some((component) => component.id === componentId);
      return isComponentCompatible(key, { ...motorcycle, coolingType: overview.coolingType ?? motorcycle.coolingType });
    } catch (error) {
      this.logger.warn(`Schedule lookup failed for motorcycle ${motorcycle.id}: ${error instanceof Error ? error.message : 'unknown error'}`);
      return isComponentCompatible(key, motorcycle);
    }
  }

  /** "Simpan hasil" (N8): only a saved result counts for the component condition. Saving twice is harmless. */
  async save(userId: string, sessionId: string) {
    const db = this.prisma.db;
    const session = await db.diagnosticSession.findFirst({ where: { id: sessionId, userId }, include: { result: true } });
    if (!session) throw new NotFoundException({ code: 'DIAGNOSTIC_SESSION_NOT_FOUND', message: 'Diagnostic session not found' });
    if (session.status === SAVED_STATUS) return { sessionId, status: SAVED_STATUS };
    if (!session.result || (session.status !== 'completed' && session.status !== 'needs_review')) {
      throw new BadRequestException({ code: 'SESSION_NOT_FINISHED', message: 'Finish the inspection before saving it' });
    }
    await db.diagnosticSession.update({ where: { id: sessionId }, data: { status: SAVED_STATUS } });
    return { sessionId, status: SAVED_STATUS };
  }

  async get(userId: string, sessionId: string) {
    const session = await this.prisma.db.diagnosticSession.findFirst({ where: { id: sessionId, userId }, include: sessionInclude });
    if (!session) throw new NotFoundException({ code: 'DIAGNOSTIC_SESSION_NOT_FOUND', message: 'Diagnostic session not found' });
    return { ...this.withNextQuestion(session), llmAvailable: !!this.ai.info };
  }

  async history(userId: string) {
    return this.prisma.db.diagnosticSession.findMany({ where: { userId }, include: { component: true, result: true }, orderBy: { startedAt: 'desc' } });
  }

  /** The user deletes one of their inspections (saved or not); questions, answers and result cascade. */
  async remove(userId: string, sessionId: string) {
    const session = await this.prisma.db.diagnosticSession.findFirst({ where: { id: sessionId, userId }, select: { id: true } });
    if (!session) throw new NotFoundException({ code: 'DIAGNOSTIC_SESSION_NOT_FOUND', message: 'Diagnostic session not found' });
    await this.prisma.db.diagnosticSession.delete({ where: { id: sessionId } });
    return { deleted: true };
  }

  async result(userId: string, sessionId: string) {
    const session = await this.prisma.db.diagnosticSession.findFirst({ where: { id: sessionId, userId }, include: { result: true } });
    if (!session) throw new NotFoundException({ code: 'DIAGNOSTIC_SESSION_NOT_FOUND', message: 'Diagnostic session not found' });
    if (!session.result) throw new NotFoundException({ code: 'DIAGNOSTIC_RESULT_NOT_FOUND', message: 'Diagnostic result is not available' });
    return { ...session.result, verdictLabel: session.result.verdict ? VERDICT_LABELS[session.result.verdict as Verdict] ?? null : null };
  }

  async answer(userId: string, sessionId: string, dto: AnswerDiagnosticDto) {
    if (!dto.answerValue?.trim() && !dto.answerText?.trim()) throw new BadRequestException('Provide answerValue or answerText');
    const db = this.prisma.db;
    const session = await db.diagnosticSession.findFirst({ where: { id: sessionId, userId }, include: sessionInclude });
    if (!session) throw new NotFoundException({ code: 'DIAGNOSTIC_SESSION_NOT_FOUND', message: 'Diagnostic session not found' });
    if (session.status !== 'in_progress' && session.status !== 'awaiting_answer') throw new BadRequestException({ code: 'SESSION_NOT_ANSWERABLE', message: 'Diagnostic session is not accepting answers' });
    const question = session.questions.find((item: any) => item.id === dto.questionId);
    if (!question) throw new BadRequestException({ code: 'QUESTION_NOT_IN_SESSION', message: 'Question does not belong to this session' });
    const answerValue = dto.answerValue?.trim() || null;
    const answerText = dto.answerText?.trim() || null;
    const options = Array.isArray(question.optionsJson) ? (question.optionsJson as unknown[]).map(String) : [];
    if (question.questionType === 'single_choice' && answerValue && options.length && !options.includes(answerValue)) {
      throw new BadRequestException({ code: 'ANSWER_NOT_AN_OPTION', message: 'Answer must be one of the question options' });
    }
    const existingAnswer = question.answers?.[0];
    if (existingAnswer) {
      if (existingAnswer.answerValue !== answerValue || existingAnswer.answerText !== answerText) {
        throw new BadRequestException({ code: 'QUESTION_ALREADY_ANSWERED', message: 'Question already has a different answer' });
      }
    } else {
      const expectedQuestion = session.questions.find((item: any) => !item.answers?.length);
      if (expectedQuestion?.id !== question.id) {
        throw new BadRequestException({ code: 'QUESTION_OUT_OF_ORDER', message: 'Answer the current question before submitting another answer' });
      }
      await db.diagnosticAnswer.create({ data: { sessionId, questionId: question.id, answerValue, answerText, answeredAt: new Date() } });
    }

    const updated = await db.diagnosticSession.findFirst({ where: { id: sessionId, userId }, include: sessionInclude });
    const safety = this.evaluateSafety(session.component, dto.answerValue, dto.answerText);
    if (safety) {
      const context = await this.serviceContext(userId, updated);
      const result = await this.finalize(updated, context, null, safety);
      return { sessionId, status: 'needs_review', safetyWarning: true, safetyMessage: safety.message, result };
    }

    const unanswered = updated.questions.find((item: any) => !item.answers?.length && item.sequence > question.sequence);
    if (unanswered) return { sessionId, status: updated.status, nextQuestion: unanswered, llmAvailable: !!this.ai.info };

    return this.advance(userId, updated);
  }

  /** After every basic question is answered: ask the LLM for a follow-up, or finish with deterministic scoring. */
  private async advance(userId: string, session: any) {
    const db = this.prisma.db;
    const context = await this.serviceContext(userId, session);
    if (!this.ai.info) {
      const result = await this.finalize(session, context, null, null, 'Analisis AI belum aktif karena provider LLM belum dikonfigurasi; hasil dihitung dari jawaban dan catatan servis.');
      return { sessionId: session.id, status: 'completed', result, llmAvailable: false };
    }
    const followupCount = session.questions.filter((item: any) => item.generatedBy === 'llm').length;
    try {
      const action = await this.ai.nextAction(await this.buildAiRequest(session, context, followupCount));
      if (action.action === 'ask_followup') {
        const next = await db.diagnosticQuestion.create({ data: {
          sessionId: session.id,
          sequence: Math.max(...session.questions.map((item: any) => item.sequence), 0) + 1,
          questionType: 'single_choice',
          questionText: action.question,
          optionsJson: action.options.map((option) => option.label),
          scoringJson: { weights: Object.fromEntries(action.options.map((option) => [option.label, option.weight])) },
          generatedBy: 'llm',
        } });
        await db.diagnosticSession.update({
          where: { id: session.id },
          data: { status: 'awaiting_answer', provider: this.ai.info.provider, model: this.ai.info.model, promptVersion: PROMPT_VERSION },
        });
        return { sessionId: session.id, status: 'awaiting_answer', nextQuestion: next, reason: action.reason, llmAvailable: true };
      }
      await db.diagnosticSession.update({ where: { id: session.id }, data: { provider: this.ai.info.provider, model: this.ai.info.model, promptVersion: PROMPT_VERSION } });
      const result = await this.finalize(session, context, action.explanation, null);
      return { sessionId: session.id, status: 'completed', result, llmAvailable: true };
    } catch (error) {
      // Never lose saved answers: fall back to the deterministic result.
      this.logger.warn(`LLM step failed for session ${session.id}: ${error instanceof Error ? error.message : 'unknown error'}`);
      const result = await this.finalize(session, context, null, null, 'Analisis AI gagal dijalankan saat ini; hasil dihitung dari jawaban dan catatan servis.');
      return { sessionId: session.id, status: 'completed', result, llmAvailable: true, aiError: true };
    }
  }

  private withNextQuestion(session: any) {
    const nextQuestion = session.questions?.find((question: any) => !question.answers?.length) || null;
    return { ...session, nextQuestion };
  }

  private evaluateSafety(component: any, answerValue?: string, answerText?: string) {
    const text = `${answerValue || ''} ${answerText || ''}`.toLowerCase();
    const key = identifyDiagnosticComponent(component);
    if (key === 'brakes' && /(tidak berfungsi|gagal|kehilangan fungsi|rem blong)/.test(text)) {
      return { message: 'Berhenti di tempat yang aman dan jangan lanjutkan perjalanan. Minta mekanik memeriksa sistem rem sebelum motor digunakan kembali.' };
    }
    if (key === 'tyres' && /(benjol|tekanan.*(hilang|sangat rendah)|kempis|rusak berat)/.test(text)) {
      return { message: 'Jangan lanjutkan perjalanan jika kondisi ban tidak aman. Berhenti di tempat aman dan minta pemeriksaan atau bantuan.' };
    }
    if (key === 'cooling' && /(overheat|panas berlebih|suhu.*panas)/.test(text)) {
      return { message: 'Berhenti di tempat aman dan tunggu mesin dingin. Jangan membuka tutup radiator saat mesin panas.' };
    }
    return null;
  }

  /** Service history for the session's component, from real records and sourced schedules only. */
  private async serviceContext(userId: string, session: any): Promise<ServiceContext> {
    const lastRecord = await this.prisma.db.maintenanceRecord.findFirst({
      where: { motorcycleId: session.motorcycleId, items: { some: { componentId: session.componentId } } },
      orderBy: { performedAt: 'desc' }, select: { performedAt: true },
    });
    let servicePercent: number | null = null;
    let wear: { extraKm: number; reasons: string[] } | null = null;
    try {
      const overview: any = await this.schedules.listForMotorcycle(userId, session.motorcycleId);
      const own = (overview.schedules ?? [])
        .filter((schedule: any) => (schedule.componentId ?? schedule.rule?.componentId) === session.componentId);
      const percents = own.filter((schedule: any) => typeof schedule.conditionPercent === 'number').map((schedule: any) => schedule.conditionPercent as number);
      servicePercent = percents.length ? Math.min(...percents) : null;
      // The schedule of this part that riding wore the most.
      const worn = own.map((schedule: any) => schedule.ridingWear).filter((w: any) => w?.extraKm > 0)
        .sort((a: any, b: any) => b.extraKm - a.extraKm)[0];
      wear = worn ? { extraKm: worn.extraKm, reasons: worn.reasons ?? [] } : null;
    } catch (error) {
      this.logger.warn(`Schedule lookup failed for session ${session.id}: ${error instanceof Error ? error.message : 'unknown error'}`);
    }
    const trips = await this.prisma.db.trip.findMany({
      where: { motorcycleId: session.motorcycleId, status: 'assigned', startedAt: { gte: new Date(Date.now() - PATTERN_DAYS * 86_400_000) } },
      select: {
        distanceMeters: true, durationSeconds: true, restSeconds: true, slowSeconds: true, stopoverSeconds: true, stopCount: true,
        uphillMeters: true, downhillMeters: true, climbMeters: true,
      },
    });
    return { hasServiceRecord: !!lastRecord, lastServiceAt: lastRecord?.performedAt ?? null, servicePercent, riding: ridingContext(trips, wear) };
  }

  private scoredAnswers(session: any) {
    return session.questions
      .filter((item: any) => item.answers?.length)
      .map((item: any) => ({
        question: item,
        scoring: item.scoringJson as QuestionScoring | null,
        answerValue: item.answers[0].answerValue as string | null,
        answerText: item.answers[0].answerText as string | null,
      }));
  }

  private async finalize(
    session: any,
    context: ServiceContext,
    explanation: AiCompleteAction['explanation'] | null,
    safety: { message: string } | null,
    aiNote?: string,
  ) {
    const answers = this.scoredAnswers(session);
    const symptom = symptomScore(answers, context.hasServiceRecord);
    const conditionPercent = combinedPercent(symptom.percent, context.servicePercent);
    const verdict = verdictFor(conditionPercent, !!safety);
    const dataSufficient = symptom.counted >= MIN_COUNTED_ANSWERS || context.servicePercent != null;

    const fromAnswers = answers
      .map((answer: any) => ({ answer, weight: answerWeight(answer, context.hasServiceRecord) }))
      .filter((entry: any) => entry.weight != null && entry.weight >= 2)
      .map((entry: any) => ({ name: entry.answer.question.questionText, evidence: [`Dari jawaban Anda: ${entry.answer.answerValue}`] }));
    const sources = [`${symptom.counted} jawaban yang dinilai`, ...(context.servicePercent != null ? ['catatan servis terakhir dan interval manual'] : [])];
    const summary = explanation?.summary
      ?? `Kondisi dihitung dari ${sources.join(' dan ')}. ${VERDICT_LABELS[verdict]}.`;
    const limitations = [
      DISCLAIMER,
      ...(explanation?.limitations ?? []),
      ...(aiNote ? [aiNote] : []),
      ...(!context.hasServiceRecord ? ['Belum ada catatan servis untuk komponen ini, jadi persentase hanya dari jawaban.'] : []),
      ...(!dataSufficient ? ['Banyak jawaban "tidak tahu" sehingga data belum cukup.'] : []),
    ];
    return this.persistResult(session.id, {
      possibleSymptoms: explanation?.possibleSymptoms?.length ? explanation.possibleSymptoms : fromAnswers,
      priority: safety ? 'urgent' : VERDICT_PRIORITY[verdict],
      recommendation: safety ? safety.message : explanation?.recommendation ?? DEFAULT_RECOMMENDATION[verdict],
      dataSufficient,
      safetyWarning: !!safety,
      limitations,
      summary,
      symptomPercent: symptom.percent,
      servicePercent: context.servicePercent,
      conditionPercent,
      verdict,
      aiExplanation: !!explanation,
      ridingContext: context.riding,
    }, safety ? 'needs_review' : 'completed', safety?.message);
  }

  private async persistResult(sessionId: string, output: any, status: string, safetyMessage?: string) {
    const result = await this.prisma.db.$transaction(async (tx: any) => {
      const data = {
        possibleSymptomsJson: output.possibleSymptoms,
        evidenceJson: output.possibleSymptoms.map((symptom: any) => ({ name: symptom.name, evidence: symptom.evidence })),
        priority: output.priority,
        recommendation: output.recommendation,
        dataSufficient: output.dataSufficient,
        safetyWarning: output.safetyWarning,
        safetyMessage: safetyMessage || null,
        limitationsJson: output.limitations,
        summary: output.summary,
        symptomPercent: output.symptomPercent,
        servicePercent: output.servicePercent,
        conditionPercent: output.conditionPercent,
        verdict: output.verdict,
        scoringVersion: SCORING_VERSION,
        aiExplanation: output.aiExplanation,
        ridingContextJson: output.ridingContext ?? Prisma.DbNull,
      };
      const prior = await tx.diagnosticResult.findUnique({ where: { sessionId } });
      const saved = prior
        ? await tx.diagnosticResult.update({ where: { sessionId }, data })
        : await tx.diagnosticResult.create({ data: { sessionId, ...data } });
      await tx.diagnosticSession.update({ where: { id: sessionId }, data: { status, completedAt: new Date() } });
      return saved;
    });
    return { ...result, verdictLabel: VERDICT_LABELS[output.verdict as Verdict] };
  }

  private async buildAiRequest(session: any, context: ServiceContext, followupCount: number): Promise<AiQuestionRequest> {
    const db = this.prisma.db;
    const [motorcycle, component] = await Promise.all([
      db.motorcycle.findUnique({ where: { id: session.motorcycleId } }),
      db.component.findUnique({ where: { id: session.componentId } }),
    ]);
    return {
      motorcycle: { brand: motorcycle.brand, model: motorcycle.model, productionYear: motorcycle.productionYear, variant: motorcycle.variant },
      component: { code: component.code, name: component.name, category: component.category },
      questions: session.questions.filter((item: any) => item.answers?.length).map((item: any) => ({
        sequence: item.sequence, questionText: item.questionText,
        answerValue: item.answers[0].answerValue, answerText: item.answers[0].answerText,
      })),
      followupCount,
      askedQuestions: session.questions.map((item: any) => item.questionText),
      service: {
        hasServiceRecord: context.hasServiceRecord,
        lastServiceAt: context.lastServiceAt?.toISOString() ?? null,
        servicePercent: context.servicePercent,
      },
      riding: context.riding,
      mustComplete: followupCount >= MAX_FOLLOWUPS,
    };
  }
}
