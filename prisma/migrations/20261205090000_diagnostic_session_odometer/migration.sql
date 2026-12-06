-- Odometer reading when an inspection was started, so a saved inspection can be
-- marked stale after the motorcycle has travelled further or been serviced.
ALTER TABLE "DiagnosticSession" ADD COLUMN "odometerValue" INTEGER;
