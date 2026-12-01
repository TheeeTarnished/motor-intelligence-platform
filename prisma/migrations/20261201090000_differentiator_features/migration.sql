-- Additive only: new columns have defaults or are nullable; existing rows keep their data.

-- AlterTable
ALTER TABLE "Motorcycle" ADD COLUMN "usageProfile" VARCHAR(30) NOT NULL DEFAULT 'normal';

-- AlterTable
ALTER TABLE "MaintenanceRule" ADD COLUMN "usageCondition" VARCHAR(30);

-- AlterTable
ALTER TABLE "Inspection" ADD COLUMN "kind" VARCHAR(30) NOT NULL DEFAULT 'manual';

-- CreateTable
CREATE TABLE "ServiceHistoryShare" (
    "id" UUID NOT NULL,
    "motorcycleId" UUID NOT NULL,
    "tokenHash" VARCHAR(64) NOT NULL,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "revokedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ServiceHistoryShare_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "Inspection_motorcycleId_kind_inspectedAt_idx" ON "Inspection"("motorcycleId", "kind", "inspectedAt");

-- CreateIndex
CREATE UNIQUE INDEX "ServiceHistoryShare_tokenHash_key" ON "ServiceHistoryShare"("tokenHash");

-- CreateIndex
CREATE INDEX "ServiceHistoryShare_motorcycleId_createdAt_idx" ON "ServiceHistoryShare"("motorcycleId", "createdAt");

-- AddForeignKey
ALTER TABLE "ServiceHistoryShare" ADD CONSTRAINT "ServiceHistoryShare_motorcycleId_fkey" FOREIGN KEY ("motorcycleId") REFERENCES "Motorcycle"("id") ON DELETE CASCADE ON UPDATE CASCADE;
