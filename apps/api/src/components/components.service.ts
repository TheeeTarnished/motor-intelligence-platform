import { Injectable } from '@nestjs/common';
import { PrismaService } from '../common/prisma.service';

@Injectable()
export class ComponentsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(filters: { category?: string; driveType?: string; coolingType?: string; vehicleCategory?: string }) {
    const components = await this.prisma.db.component.findMany({ where: { isActive: true, ...(filters.category ? { category: filters.category } : {}) }, orderBy: [{ category: 'asc' }, { name: 'asc' }] });
    return components.filter((component) => {
      const applicability: any = component.applicability;
      if (!applicability || typeof applicability !== 'object') return true;
      if (filters.driveType && applicability.driveTypes && !applicability.driveTypes.includes(filters.driveType)) return false;
      if (filters.coolingType && applicability.coolingTypes && !applicability.coolingTypes.includes(filters.coolingType)) return false;
      if (filters.vehicleCategory && applicability.categories && !applicability.categories.includes(filters.vehicleCategory)) return false;
      return true;
    });
  }
}
