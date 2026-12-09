-- Rest time and journey segments for GPS trips (additive only).
-- AlterTable
ALTER TABLE "Trip" ADD COLUMN     "journeyId" VARCHAR(64),
ADD COLUMN     "restSeconds" INTEGER NOT NULL DEFAULT 0;

