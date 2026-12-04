-- Additive only: category-scoped maintenance rules, sourced ranges, tasks, covered models.

-- AlterTable
ALTER TABLE "Component" ADD COLUMN "groupName" VARCHAR(50);

-- AlterTable
ALTER TABLE "MaintenanceRule" ADD COLUMN "intervalKmMax" INTEGER,
ADD COLUMN "intervalMonthsMax" INTEGER,
ADD COLUMN "vehicleCategory" VARCHAR(30),
ADD COLUMN "coolingType" VARCHAR(20),
ADD COLUMN "task" VARCHAR(20),
ADD COLUMN "scheduleKind" VARCHAR(20) NOT NULL DEFAULT 'recurring',
ADD COLUMN "atKm" INTEGER,
ADD COLUMN "signsText" TEXT;

-- AlterTable
ALTER TABLE "MaintenanceItem" ADD COLUMN "task" VARCHAR(20);

-- AlterTable
ALTER TABLE "MaintenanceSchedule" ADD COLUMN "overdueOdometer" INTEGER,
ADD COLUMN "overdueDate" TIMESTAMP(3);

-- CreateTable
CREATE TABLE "MaintenanceSourceModel" (
    "id" UUID NOT NULL,
    "sourceReference" VARCHAR(1000) NOT NULL,
    "sourceVersion" VARCHAR(100) NOT NULL,
    "vehicleCategory" VARCHAR(30) NOT NULL,
    "brand" VARCHAR(100) NOT NULL,
    "model" VARCHAR(100) NOT NULL,
    "sourceName" VARCHAR(150),
    "engineCc" INTEGER,
    "coolingType" VARCHAR(20),
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "MaintenanceSourceModel_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "MaintenanceRule_vehicleCategory_isActive_idx" ON "MaintenanceRule"("vehicleCategory", "isActive");

-- CreateIndex
CREATE INDEX "MaintenanceSourceModel_brand_model_isActive_idx" ON "MaintenanceSourceModel"("brand", "model", "isActive");

-- CreateIndex
CREATE UNIQUE INDEX "MaintenanceSourceModel_version_category_model_key" ON "MaintenanceSourceModel"("sourceVersion", "vehicleCategory", "brand", "model");
