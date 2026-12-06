-- Additive: fuel system per motorcycle / source model, and rule requirements (brake type, fuel system).
ALTER TABLE "Motorcycle" ADD COLUMN "fuelSystem" VARCHAR(20);
ALTER TABLE "MaintenanceSourceModel" ADD COLUMN "fuelSystem" VARCHAR(20);
ALTER TABLE "MaintenanceRule" ADD COLUMN "requires" JSONB;
