const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const components = [
  ['brakes', 'Sistem rem', 'safety'],
  ['engine-oil', 'Oli mesin', 'engine'],
  ['battery', 'Aki', 'electrical'],
  ['tires', 'Ban', 'safety'],
  ['chain-gears', 'Rantai dan gear', 'drivetrain'],
  ['spark-plug', 'Busi', 'engine'],
  ['air-filter', 'Filter udara', 'engine'],
  ['cooling-system', 'Sistem pendingin', 'cooling'],
];

async function main() {
  for (const [code, name, category] of components) {
    const existingByCode = await prisma.component.findUnique({ where: { code } });
    if (existingByCode) {
      await prisma.component.update({
        where: { id: existingByCode.id },
        data: { name, category, isActive: true },
      });
      continue;
    }

    const existingByName = await prisma.component.findFirst({ where: { name } });
    if (existingByName) {
      await prisma.component.update({
        where: { id: existingByName.id },
        data: { code, category, isActive: true },
      });
      continue;
    }

    await prisma.component.create({
      data: { code, name, category, isActive: true },
    });
  }

  // Deliberately do not seed generic maintenance intervals. Rules must be
  // imported with a traceable source applicable to a vehicle profile.
}

main()
  .catch((error) => {
    console.error('Component catalog seed failed:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
