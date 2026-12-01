import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';

export const MAX_PHOTO_BYTES = 5 * 1024 * 1024;
export const MAX_PHOTOS_PER_RECORD = 5;

/** Detects the image type from its bytes; the client-declared MIME type is not trusted. */
export function detectImageType(data: Buffer): 'image/jpeg' | 'image/png' | 'image/webp' | null {
  if (data.length >= 3 && data[0] === 0xff && data[1] === 0xd8 && data[2] === 0xff) return 'image/jpeg';
  if (data.length >= 8 && data.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'image/png';
  if (data.length >= 12 && data.subarray(0, 4).toString('ascii') === 'RIFF' && data.subarray(8, 12).toString('ascii') === 'WEBP') return 'image/webp';
  return null;
}

const photoMeta = { id: true, maintenanceRecordId: true, mimeType: true, sizeBytes: true, createdAt: true };

@Injectable()
export class PhotosService {
  constructor(private readonly prisma: PrismaService) {}

  async upload(ownerId: string, motorcycleId: string, recordId: string, file?: { buffer: Buffer; size: number }) {
    await this.assertRecord(ownerId, motorcycleId, recordId);
    if (!file?.buffer?.length) throw new BadRequestException({ code: 'PHOTO_REQUIRED', message: 'Upload one image in the "photo" field' });
    if (file.buffer.length > MAX_PHOTO_BYTES) throw new BadRequestException({ code: 'PHOTO_TOO_LARGE', message: 'Photo must be at most 5 MB' });
    const mimeType = detectImageType(file.buffer);
    if (!mimeType) throw new BadRequestException({ code: 'PHOTO_TYPE_NOT_ALLOWED', message: 'Only JPG, PNG, or WebP images are allowed' });
    return this.prisma.db.$transaction(async (tx: any) => {
      // Lock the record row so concurrent uploads cannot exceed the per-record limit.
      await tx.$queryRaw`SELECT id FROM "MaintenanceRecord" WHERE id = ${recordId}::uuid FOR UPDATE`;
      const count = await tx.serviceProofPhoto.count({ where: { maintenanceRecordId: recordId } });
      if (count >= MAX_PHOTOS_PER_RECORD) throw new BadRequestException({ code: 'PHOTO_LIMIT_REACHED', message: 'A service record can have at most 5 photos' });
      return tx.serviceProofPhoto.create({
        data: { maintenanceRecordId: recordId, mimeType, sizeBytes: file.buffer.length, data: file.buffer },
        select: photoMeta,
      });
    });
  }

  async list(ownerId: string, motorcycleId: string, recordId: string) {
    await this.assertRecord(ownerId, motorcycleId, recordId);
    return this.prisma.db.serviceProofPhoto.findMany({ where: { maintenanceRecordId: recordId }, select: photoMeta, orderBy: { createdAt: 'asc' } });
  }

  async get(ownerId: string, motorcycleId: string, recordId: string, photoId: string) {
    await this.assertRecord(ownerId, motorcycleId, recordId);
    const photo = await this.prisma.db.serviceProofPhoto.findFirst({ where: { id: photoId, maintenanceRecordId: recordId } });
    if (!photo) throw new NotFoundException({ code: 'PHOTO_NOT_FOUND', message: 'Photo not found' });
    return photo;
  }

  async remove(ownerId: string, motorcycleId: string, recordId: string, photoId: string) {
    await this.assertRecord(ownerId, motorcycleId, recordId);
    const result = await this.prisma.db.serviceProofPhoto.deleteMany({ where: { id: photoId, maintenanceRecordId: recordId } });
    if (result.count !== 1) throw new NotFoundException({ code: 'PHOTO_NOT_FOUND', message: 'Photo not found' });
    return { deleted: true };
  }

  private async assertRecord(ownerId: string, motorcycleId: string, recordId: string) {
    const record = await this.prisma.db.maintenanceRecord.findFirst({
      where: { id: recordId, motorcycleId, motorcycle: { ownerId } }, select: { id: true },
    });
    if (!record) throw new NotFoundException({ code: 'MAINTENANCE_RECORD_NOT_FOUND', message: 'Maintenance record not found' });
  }
}
