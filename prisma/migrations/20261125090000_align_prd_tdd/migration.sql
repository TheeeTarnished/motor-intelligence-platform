-- Align the existing schema with PRD/TDD v1.0 while preserving existing user,
-- motorcycle, maintenance, inspection, and schedule data.

-- The new API expects bcrypt hashes, while the legacy password hash format and
-- reset workflow are undocumented. Preserve legacy hashes verbatim for an
-- explicit future migration decision instead of forcing a potentially unsafe
-- reset or marking every existing user inactive without approval.
ALTER TABLE "User" RENAME COLUMN "password" TO "passwordHash";
ALTER TABLE "User" ADD COLUMN "phone" VARCHAR(30);

ALTER TABLE "Motorcycle" ADD COLUMN "variant" VARCHAR(100);
ALTER TABLE "Motorcycle" ADD COLUMN "driveType" VARCHAR(30);
ALTER TABLE "Motorcycle" ADD COLUMN "coolingType" VARCHAR(30);
ALTER TABLE "Motorcycle" ADD COLUMN "frontBrakeType" VARCHAR(30);
ALTER TABLE "Motorcycle" ADD COLUMN "rearBrakeType" VARCHAR(30);
ALTER TABLE "Motorcycle" ALTER COLUMN "currentOdometer" SET DEFAULT 0;
UPDATE "Motorcycle" SET "currentOdometer" = 0 WHERE "currentOdometer" IS NULL;
ALTER TABLE "Motorcycle" ALTER COLUMN "currentOdometer" SET NOT NULL;
CREATE INDEX "Motorcycle_brand_model_productionYear_idx" ON "Motorcycle"("brand", "model", "productionYear");

ALTER TABLE "Component" ADD COLUMN "code" VARCHAR(50);
ALTER TABLE "Component" ADD COLUMN "applicability" JSONB;
UPDATE "Component" SET "code" = 'legacy-' || "id"::text WHERE "code" IS NULL;
ALTER TABLE "Component" ALTER COLUMN "code" SET NOT NULL;
CREATE UNIQUE INDEX "Component_code_key" ON "Component"("code");
CREATE INDEX "Component_category_isActive_idx" ON "Component"("category", "isActive");

CREATE TABLE "MotorcycleComponent" (
    "id" UUID NOT NULL,
    "motorcycleId" UUID NOT NULL,
    "componentId" UUID NOT NULL,
    "lastReplacedAt" TIMESTAMP(3),
    "lastReplacedOdometer" INTEGER,
    "notes" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "MotorcycleComponent_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "MotorcycleComponent_motorcycleId_componentId_key" ON "MotorcycleComponent"("motorcycleId", "componentId");
CREATE INDEX "MotorcycleComponent_componentId_idx" ON "MotorcycleComponent"("componentId");
ALTER TABLE "MotorcycleComponent" ADD CONSTRAINT "MotorcycleComponent_motorcycleId_fkey" FOREIGN KEY ("motorcycleId") REFERENCES "Motorcycle"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "MotorcycleComponent" ADD CONSTRAINT "MotorcycleComponent_componentId_fkey" FOREIGN KEY ("componentId") REFERENCES "Component"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE "MaintenanceRule" ADD COLUMN "brand" VARCHAR(100);
ALTER TABLE "MaintenanceRule" ADD COLUMN "model" VARCHAR(100);
ALTER TABLE "MaintenanceRule" ADD COLUMN "productionYearFrom" INTEGER;
ALTER TABLE "MaintenanceRule" ADD COLUMN "productionYearTo" INTEGER;
ALTER TABLE "MaintenanceRule" ADD COLUMN "variant" VARCHAR(100);
ALTER TABLE "MaintenanceRule" ADD COLUMN "intervalMonths" INTEGER;
ALTER TABLE "MaintenanceRule" ADD COLUMN "sourceReference" VARCHAR(1000);
ALTER TABLE "MaintenanceRule" ADD COLUMN "sourceVersion" VARCHAR(100);
CREATE INDEX "MaintenanceRule_componentId_isActive_idx" ON "MaintenanceRule"("componentId", "isActive");
CREATE INDEX "MaintenanceRule_vehicle_profile_idx" ON "MaintenanceRule"("brand", "model", "productionYearFrom", "productionYearTo");

ALTER TABLE "MaintenanceRecord" ADD COLUMN "type" VARCHAR(30) NOT NULL DEFAULT 'maintenance';
CREATE INDEX "MaintenanceItem_componentId_idx" ON "MaintenanceItem"("componentId");
CREATE INDEX "InspectionItem_componentId_idx" ON "InspectionItem"("componentId");

CREATE UNIQUE INDEX "MaintenanceSchedule_motorcycleId_ruleId_key" ON "MaintenanceSchedule"("motorcycleId", "ruleId");

CREATE TABLE "RefreshToken" (
    "id" UUID NOT NULL,
    "userId" UUID NOT NULL,
    "tokenHash" VARCHAR(64) NOT NULL,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "revokedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "RefreshToken_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "RefreshToken_tokenHash_key" ON "RefreshToken"("tokenHash");
CREATE INDEX "RefreshToken_userId_expiresAt_idx" ON "RefreshToken"("userId", "expiresAt");
ALTER TABLE "RefreshToken" ADD CONSTRAINT "RefreshToken_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "Notification" (
    "id" UUID NOT NULL,
    "userId" UUID NOT NULL,
    "motorcycleId" UUID,
    "scheduleRuleId" UUID,
    "title" VARCHAR(160) NOT NULL,
    "body" VARCHAR(1000) NOT NULL,
    "status" VARCHAR(20) NOT NULL DEFAULT 'unread',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "readAt" TIMESTAMP(3),
    CONSTRAINT "Notification_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "Notification_userId_status_createdAt_idx" ON "Notification"("userId", "status", "createdAt");
CREATE INDEX "Notification_motorcycleId_idx" ON "Notification"("motorcycleId");
ALTER TABLE "Notification" ADD CONSTRAINT "Notification_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "Notification" ADD CONSTRAINT "Notification_motorcycleId_fkey" FOREIGN KEY ("motorcycleId") REFERENCES "Motorcycle"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "Notification" ADD CONSTRAINT "Notification_scheduleRuleId_fkey" FOREIGN KEY ("scheduleRuleId") REFERENCES "MaintenanceRule"("id") ON DELETE SET NULL ON UPDATE CASCADE;

CREATE TABLE "DiagnosticSession" (
    "id" UUID NOT NULL,
    "userId" UUID NOT NULL,
    "motorcycleId" UUID NOT NULL,
    "componentId" UUID NOT NULL,
    "status" VARCHAR(30) NOT NULL DEFAULT 'in_progress',
    "startedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "completedAt" TIMESTAMP(3),
    "provider" VARCHAR(100),
    "model" VARCHAR(150),
    "promptVersion" VARCHAR(100),
    CONSTRAINT "DiagnosticSession_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "DiagnosticSession_userId_startedAt_idx" ON "DiagnosticSession"("userId", "startedAt");
CREATE INDEX "DiagnosticSession_motorcycleId_startedAt_idx" ON "DiagnosticSession"("motorcycleId", "startedAt");
CREATE INDEX "DiagnosticSession_status_idx" ON "DiagnosticSession"("status");
ALTER TABLE "DiagnosticSession" ADD CONSTRAINT "DiagnosticSession_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DiagnosticSession" ADD CONSTRAINT "DiagnosticSession_motorcycleId_fkey" FOREIGN KEY ("motorcycleId") REFERENCES "Motorcycle"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DiagnosticSession" ADD CONSTRAINT "DiagnosticSession_componentId_fkey" FOREIGN KEY ("componentId") REFERENCES "Component"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TABLE "DiagnosticQuestion" (
    "id" UUID NOT NULL,
    "sessionId" UUID NOT NULL,
    "sequence" INTEGER NOT NULL,
    "questionType" VARCHAR(30) NOT NULL,
    "questionText" VARCHAR(2000) NOT NULL,
    "optionsJson" JSONB,
    "generatedBy" VARCHAR(30) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "DiagnosticQuestion_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "DiagnosticQuestion_sessionId_sequence_key" ON "DiagnosticQuestion"("sessionId", "sequence");
CREATE INDEX "DiagnosticQuestion_sessionId_sequence_idx" ON "DiagnosticQuestion"("sessionId", "sequence");
ALTER TABLE "DiagnosticQuestion" ADD CONSTRAINT "DiagnosticQuestion_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES "DiagnosticSession"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "DiagnosticAnswer" (
    "id" UUID NOT NULL,
    "sessionId" UUID NOT NULL,
    "questionId" UUID NOT NULL,
    "answerValue" JSONB,
    "answerText" VARCHAR(5000),
    "answeredAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "DiagnosticAnswer_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "DiagnosticAnswer_questionId_key" ON "DiagnosticAnswer"("questionId");
CREATE INDEX "DiagnosticAnswer_sessionId_answeredAt_idx" ON "DiagnosticAnswer"("sessionId", "answeredAt");
ALTER TABLE "DiagnosticAnswer" ADD CONSTRAINT "DiagnosticAnswer_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES "DiagnosticSession"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "DiagnosticAnswer" ADD CONSTRAINT "DiagnosticAnswer_questionId_fkey" FOREIGN KEY ("questionId") REFERENCES "DiagnosticQuestion"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TABLE "DiagnosticResult" (
    "id" UUID NOT NULL,
    "sessionId" UUID NOT NULL,
    "possibleSymptomsJson" JSONB NOT NULL,
    "evidenceJson" JSONB NOT NULL,
    "priority" VARCHAR(30) NOT NULL,
    "recommendation" TEXT NOT NULL,
    "dataSufficient" BOOLEAN NOT NULL,
    "safetyWarning" BOOLEAN NOT NULL DEFAULT false,
    "safetyMessage" TEXT,
    "limitationsJson" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "DiagnosticResult_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "DiagnosticResult_sessionId_key" ON "DiagnosticResult"("sessionId");
ALTER TABLE "DiagnosticResult" ADD CONSTRAINT "DiagnosticResult_sessionId_fkey" FOREIGN KEY ("sessionId") REFERENCES "DiagnosticSession"("id") ON DELETE CASCADE ON UPDATE CASCADE;
