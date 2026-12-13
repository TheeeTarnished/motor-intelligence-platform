-- Riding pattern used for a diagnostic result (additive only).
-- AlterTable
ALTER TABLE "DiagnosticResult" ADD COLUMN     "ridingContextJson" JSONB;
