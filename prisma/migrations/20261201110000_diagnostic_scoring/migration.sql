-- Additive only: scoring metadata for diagnostic questions and results.

-- AlterTable
ALTER TABLE "DiagnosticQuestion" ADD COLUMN "scoringJson" JSONB;

-- AlterTable
ALTER TABLE "DiagnosticResult" ADD COLUMN "symptomPercent" INTEGER,
ADD COLUMN "servicePercent" INTEGER,
ADD COLUMN "conditionPercent" INTEGER,
ADD COLUMN "summary" TEXT,
ADD COLUMN "verdict" VARCHAR(30),
ADD COLUMN "scoringVersion" VARCHAR(30),
ADD COLUMN "aiExplanation" BOOLEAN NOT NULL DEFAULT false;
