-- Additive only: new table for service proof photos.

-- CreateTable
CREATE TABLE "ServiceProofPhoto" (
    "id" UUID NOT NULL,
    "maintenanceRecordId" UUID NOT NULL,
    "mimeType" VARCHAR(30) NOT NULL,
    "sizeBytes" INTEGER NOT NULL,
    "data" BYTEA NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "ServiceProofPhoto_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "ServiceProofPhoto_maintenanceRecordId_createdAt_idx" ON "ServiceProofPhoto"("maintenanceRecordId", "createdAt");

-- AddForeignKey
ALTER TABLE "ServiceProofPhoto" ADD CONSTRAINT "ServiceProofPhoto_maintenanceRecordId_fkey" FOREIGN KEY ("maintenanceRecordId") REFERENCES "MaintenanceRecord"("id") ON DELETE CASCADE ON UPDATE CASCADE;
