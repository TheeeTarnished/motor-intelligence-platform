import 'reflect-metadata';
import { PrismaClient } from '@prisma/client';
import { SPEC_FACTS, resolveModelSpecs } from './model-specs';

/**
 * One-off correction of saved motorcycles: sets the fuel system and brake types the spec table fixes
 * for each motorcycle's model and year. Facts the table leaves to the user are not touched.
 * Usage: npm run apply:model-specs [-- --dry-run]
 */
async function main() {
  const dryRun = process.argv.includes('--dry-run');
  const prisma = new PrismaClient();
  try {
    const motorcycles = await prisma.motorcycle.findMany({
      select: { id: true, brand: true, model: true, productionYear: true, fuelSystem: true, frontBrakeType: true, rearBrakeType: true },
    });
    let changed = 0;
    for (const m of motorcycles) {
      const specs = resolveModelSpecs(m.brand, m.model, m.productionYear);
      const data: Record<string, string> = {};
      for (const fact of SPEC_FACTS) {
        const value = specs[fact];
        if (value && m[fact] !== value) data[fact] = value;
      }
      if (!Object.keys(data).length) continue;
      changed += 1;
      console.log(`${m.brand} ${m.model} ${m.productionYear}: ${Object.entries(data).map(([k, v]) => `${k} ${m[k as keyof typeof m] ?? '-'} -> ${v}`).join(', ')}`);
      if (!dryRun) await prisma.motorcycle.update({ where: { id: m.id }, data });
    }
    console.log(`${dryRun ? 'Would update' : 'Updated'} ${changed} of ${motorcycles.length} motorcycles.`);
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error) => { console.error(error); process.exit(1); });
