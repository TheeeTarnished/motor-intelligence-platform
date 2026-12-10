-- Traffic and slopes per GPS trip, read on the phone (additive only; existing trips stay null).
-- AlterTable
ALTER TABLE "Trip" ADD COLUMN     "climbMeters" INTEGER,
ADD COLUMN     "descentMeters" INTEGER,
ADD COLUMN     "downhillMeters" INTEGER,
ADD COLUMN     "slowSeconds" INTEGER,
ADD COLUMN     "stopCount" INTEGER,
ADD COLUMN     "stopoverSeconds" INTEGER,
ADD COLUMN     "uphillMeters" INTEGER;
