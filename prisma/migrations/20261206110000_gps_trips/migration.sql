-- GPS trip summaries (route stays on the phone) and odometer source (additive only).
-- AlterTable
ALTER TABLE "Motorcycle" ADD COLUMN     "tripMetersCarry" INTEGER NOT NULL DEFAULT 0;

-- AlterTable
ALTER TABLE "OdometerLog" ADD COLUMN     "source" VARCHAR(10) NOT NULL DEFAULT 'manual';

-- CreateTable
CREATE TABLE "Trip" (
    "id" UUID NOT NULL,
    "ownerId" UUID NOT NULL,
    "motorcycleId" UUID,
    "clientTripId" VARCHAR(64) NOT NULL,
    "status" VARCHAR(20) NOT NULL DEFAULT 'unassigned',
    "source" VARCHAR(10) NOT NULL,
    "startedAt" TIMESTAMP(3) NOT NULL,
    "endedAt" TIMESTAMP(3) NOT NULL,
    "distanceMeters" INTEGER NOT NULL,
    "durationSeconds" INTEGER NOT NULL,
    "avgSpeedKmh" DOUBLE PRECISION NOT NULL,
    "maxSpeedKmh" DOUBLE PRECISION NOT NULL,
    "flagged" BOOLEAN NOT NULL DEFAULT false,
    "flagReason" VARCHAR(200),
    "kmAdded" INTEGER,
    "odometerBefore" INTEGER,
    "odometerAfter" INTEGER,
    "carryBefore" INTEGER,
    "carryAfter" INTEGER,
    "odometerLogId" UUID,
    "assignedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "Trip_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "Trip_ownerId_status_idx" ON "Trip"("ownerId", "status");

-- CreateIndex
CREATE INDEX "Trip_motorcycleId_startedAt_idx" ON "Trip"("motorcycleId", "startedAt");

-- CreateIndex
CREATE UNIQUE INDEX "Trip_ownerId_clientTripId_key" ON "Trip"("ownerId", "clientTripId");

-- AddForeignKey
ALTER TABLE "Trip" ADD CONSTRAINT "Trip_ownerId_fkey" FOREIGN KEY ("ownerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "Trip" ADD CONSTRAINT "Trip_motorcycleId_fkey" FOREIGN KEY ("motorcycleId") REFERENCES "Motorcycle"("id") ON DELETE CASCADE ON UPDATE CASCADE;

