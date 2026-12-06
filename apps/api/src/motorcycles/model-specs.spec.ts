import { readFileSync } from 'fs';
import { join } from 'path';
import { modelSpecKeys, resolveModelSpecs, withModelSpecs } from './model-specs';
import { MotorcyclesService } from './motorcycles.service';

describe('model spec table', () => {
  it('covers exactly the models in the maintenance data sources', () => {
    const sourced = new Set<string>();
    for (const name of ['matic', 'bebek', 'kopling']) {
      const file = JSON.parse(readFileSync(join(__dirname, `../../../../docs/data/${name}-maintenance-v1.json`), 'utf8'));
      for (const m of file.models) sourced.add(`${m.brand}|${m.model}`);
    }
    expect(new Set(modelSpecKeys())).toEqual(sourced);
  });

  it('follows the change-over year from carburetor to injection, leaving that year to the user', () => {
    expect(resolveModelSpecs('Honda', 'Beat', 2010).fuelSystem).toBe('carburetor');
    const changeOver = resolveModelSpecs('Honda', 'Beat', 2012);
    expect(changeOver.fuelSystem).toBeNull();
    expect(changeOver.notes.fuelSystem).toContain('Oktober 2012');
    expect(resolveModelSpecs('honda', ' beat ', 2015).fuelSystem).toBe('fi');
  });

  it('fixes brakes per model and year and leaves variant-dependent ones open', () => {
    expect(resolveModelSpecs('Yamaha', 'V-Ixion', 2010).rearBrakeType).toBe('drum');
    expect(resolveModelSpecs('Yamaha', 'V-Ixion', 2016).rearBrakeType).toBe('disc');
    const vario = resolveModelSpecs('Honda', 'Vario 160', 2023);
    expect([vario.fuelSystem, vario.frontBrakeType, vario.rearBrakeType]).toEqual(['fi', 'disc', null]);
    expect(vario.notes.rearBrakeType).toContain('ABS');
    expect(resolveModelSpecs('Honda', 'Supra Fit', 2005).frontBrakeType).toBeNull();
  });

  it('marks every kopling model as cable clutch and leaves other categories without a clutch type', () => {
    expect(resolveModelSpecs('Kawasaki', 'Ninja 250', 2015).clutchType).toBe('cable');
    expect(resolveModelSpecs('Yamaha', 'YZF-R25', 2020).clutchType).toBe('cable');
    expect(resolveModelSpecs('Honda', 'Supra X 125', 2015).clutchType).toBeNull();
    expect(resolveModelSpecs('Honda', 'Vario 125', 2020).clutchType).toBeNull();
  });

  it('reports models outside the table as not covered', () => {
    expect(resolveModelSpecs('Honda', 'Motor Lain', 2020)).toMatchObject({ covered: false, fuelSystem: null });
  });

  it('overrides only the facts the table fixes', () => {
    const specs = resolveModelSpecs('Honda', 'Vario 160', 2023);
    expect(withModelSpecs({ fuelSystem: 'carburetor', frontBrakeType: 'drum', rearBrakeType: 'disc' }, specs))
      .toEqual({ fuelSystem: 'fi', frontBrakeType: 'disc', rearBrakeType: 'disc' });
  });
});

describe('MotorcyclesService applies the spec table on save', () => {
  const prismaWith = (existing?: any) => {
    const db: any = {
      maintenanceSourceModel: { findMany: jest.fn().mockResolvedValue([{ coolingType: 'air', fuelSystem: 'fi' }]) },
      motorcycle: {
        create: jest.fn(({ data }) => data),
        findFirst: jest.fn().mockResolvedValue(existing),
        findUnique: jest.fn().mockResolvedValue(existing),
        update: jest.fn(({ data }) => data),
      },
    };
    return { db } as any;
  };

  it('replaces client values with the fixed ones on create', async () => {
    const prisma = prismaWith();
    const service = new MotorcyclesService(prisma);
    const saved: any = await service.create('u', {
      brand: 'Honda', model: 'Beat', productionYear: 2010, currentOdometer: 0,
      fuelSystem: 'fi', frontBrakeType: 'drum', rearBrakeType: 'disc',
    });
    expect([saved.fuelSystem, saved.frontBrakeType, saved.rearBrakeType]).toEqual(['carburetor', 'disc', 'drum']);
  });

  it('does not fill a change-over year from the maintenance source', async () => {
    const service = new MotorcyclesService(prismaWith());
    const saved: any = await service.create('u', { brand: 'Honda', model: 'Revo Fit', productionYear: 2014, currentOdometer: 0 });
    expect(saved.fuelSystem).toBeNull();
  });

  it('re-applies the table when the year changes on update', async () => {
    const existing = { id: 'm', brand: 'Yamaha', model: 'V-Ixion', productionYear: 2010, rearBrakeType: 'drum', currentOdometer: 0 };
    const service = new MotorcyclesService(prismaWith(existing));
    const saved: any = await service.update('u', 'm', { productionYear: 2016, rearBrakeType: 'drum' });
    expect(saved.rearBrakeType).toBe('disc');
  });
});
