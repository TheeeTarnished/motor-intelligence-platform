/**
 * Fuel system and brake types per catalog model and production year (Indonesian market).
 * Sources and confidence per model: docs/data/spesifikasi-bahan-bakar-rem.md.
 *
 * A value found here is fixed: the API applies it on every save and the app shows it read-only.
 * No value (variant-dependent, a model-change year, or no reliable data) means the user picks it.
 * In the year a model switched (e.g. carburetor -> injection) old stock was still sold, so that year is left to the user.
 */

export type SpecFact = 'fuelSystem' | 'frontBrakeType' | 'rearBrakeType';
export const SPEC_FACTS: readonly SpecFact[] = ['fuelSystem', 'frontBrakeType', 'rearBrakeType'];

interface Period { from?: number; until?: number; value: string }
interface FactSpec { periods: Period[]; note?: string }
type ModelSpec = Record<SpecFact, FactSpec>;

const always = (value: string): FactSpec => ({ periods: [{ value }] });
const userPicks = (note: string): FactSpec => ({ periods: [], note });
/** `before` up to `lastBefore`, `after` from `firstAfter`; the years in between are left to the user. */
const changed = (before: string, lastBefore: number, after: string, firstAfter: number, note: string): FactSpec =>
  ({ periods: [{ until: lastBefore, value: before }, { from: firstAfter, value: after }], note });

const FI = always('fi');
const CARB = always('carburetor');
const DISC = always('disc');
const DRUM = always('drum');
const FRONT_VARIANT = userPicks('Tergantung tipe: ada versi rem depan cakram dan tromol.');
const REAR_VARIANT_ABS = userPicks('Tergantung tipe: CBS memakai tromol, ABS memakai cakram.');

const spec = (fuelSystem: FactSpec, frontBrakeType: FactSpec, rearBrakeType: FactSpec): ModelSpec =>
  ({ fuelSystem, frontBrakeType, rearBrakeType });

const NON_CLUTCH_MODEL_SPECS: Record<string, ModelSpec> = {
  // Matic
  'Honda|Beat': spec(changed('carburetor', 2011, 'fi', 2013, 'BeAT injeksi dirilis Oktober 2012; tahun 2012 ada versi karburator dan injeksi.'), DISC, DRUM),
  'Honda|BeAT Street': spec(FI, DISC, DRUM),
  'Honda|Genio': spec(FI, DISC, DRUM),
  'Honda|Vario 125': spec(FI, DISC, DRUM),
  'Honda|Vario 160': spec(FI, DISC, REAR_VARIANT_ABS),
  'Honda|Scoopy': spec(changed('carburetor', 2012, 'fi', 2014, 'Scoopy injeksi dirilis Februari 2013; tahun 2013 ada versi karburator dan injeksi.'), DISC, DRUM),
  'Honda|PCX 160': spec(FI, DISC, DISC),
  'Honda|ADV 160': spec(FI, DISC, DISC),
  'Honda|Stylo 160': spec(FI, DISC, REAR_VARIANT_ABS),
  'Yamaha|Mio M3': spec(FI, DISC, DRUM),
  'Yamaha|Lexi LX 155': spec(FI, DISC, DRUM),
  'Yamaha|Nmax': spec(FI, DISC, DISC),
  'Yamaha|Aerox 155': spec(FI, DISC, changed('drum', 2024, 'disc', 2026, 'Aerox Alpha (akhir 2024) memakai cakram belakang; tahun 2025 ada model lama bertromol.')),
  'Yamaha|Gear 125': spec(FI, DISC, DRUM),
  'Yamaha|Fazzio': spec(FI, DISC, DRUM),
  'Yamaha|Grand Filano': spec(FI, DISC, DRUM),
  'Suzuki|Address FI': spec(FI, DISC, DRUM),
  'Suzuki|Nex II': spec(FI, DISC, DRUM),
  'Suzuki|Nex Crossover': spec(FI, DISC, DRUM),
  'Suzuki|Burgman Street 125EX': spec(FI, DISC, DRUM),

  // Bebek (manual tanpa kopling)
  'Honda|Supra X 125': spec(FI, FRONT_VARIANT, DRUM),
  'Honda|Revo X': spec(FI, DISC, DRUM),
  'Honda|Revo Fit': spec(changed('carburetor', 2013, 'fi', 2015, 'Revo injeksi dirilis Januari 2014; tahun 2014 ada versi karburator dan injeksi.'), FRONT_VARIANT, DRUM),
  'Honda|Super Cub C125': spec(FI, DISC, DRUM),
  'Honda|CT125': spec(FI, DISC, DISC),
  'Honda|Supra': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|Supra Fit': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|Supra X (karburator)': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|Kharisma': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|Grand': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|Astrea': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|Blade': spec(changed('carburetor', 2013, 'fi', 2015, 'Blade 125 FI dirilis Maret 2014; tahun 2014 ada versi karburator dan injeksi.'), FRONT_VARIANT, DRUM),
  'Honda|Revo (lama)': spec(changed('carburetor', 2013, 'fi', 2015, 'Revo injeksi dirilis Januari 2014; tahun 2014 ada versi karburator dan injeksi.'), FRONT_VARIANT, DRUM),
  'Yamaha|Jupiter Z1': spec(FI, DISC, DRUM),
  'Yamaha|Vega Force': spec(FI, DISC, DRUM),
  'Yamaha|Jupiter Z': spec(CARB, FRONT_VARIANT, DRUM),
  'Yamaha|Vega R': spec(CARB, FRONT_VARIANT, DRUM),
  'Yamaha|Vega ZR': spec(CARB, FRONT_VARIANT, DRUM),
  'Yamaha|Crypton': spec(CARB, FRONT_VARIANT, DRUM),
  'Suzuki|Shogun 110': spec(CARB, FRONT_VARIANT, DRUM),
  'Suzuki|Shogun 125': spec({ periods: [{ until: 2007, value: 'carburetor' }], note: 'Shogun 125 FI hadir 2008, versi karburator juga masih ada.' }, FRONT_VARIANT, DRUM),
  'Suzuki|Smash': spec(changed('carburetor', 2016, 'fi', 2018, 'Smash 115 FI dirilis 2017; tahun 2017 ada versi karburator dan injeksi.'), FRONT_VARIANT, DRUM),
  'Kawasaki|Kaze': spec(CARB, FRONT_VARIANT, DRUM),
  'Kawasaki|Blitz': spec(CARB, FRONT_VARIANT, DRUM),

};

/**
 * Kopling (manual dengan kopling tangan). Every catalog model here has a cable clutch from the factory;
 * no stock hydraulic clutch was found (hydraulic only as an aftermarket modification).
 */
const CLUTCH_MODEL_SPECS: Record<string, ModelSpec> = {
  'Honda|CB150R': spec(FI, DISC, DISC),
  'Honda|CBR150R': spec(changed('carburetor', 2010, 'fi', 2012, 'CBR150R injeksi masuk Indonesia Juni 2011; tahun 2011 ada versi karburator dan injeksi.'), DISC, DISC),
  'Honda|Verza 150': spec(FI, DISC, DRUM),
  'Honda|CB150X': spec(FI, DISC, DISC),
  'Honda|CRF150L': spec(FI, DISC, DISC),
  'Honda|CBR250RR': spec(FI, DISC, DISC),
  'Honda|Supra GTR 150': spec(FI, DISC, DISC),
  'Honda|Tiger': spec(CARB, DISC, userPicks('Tergantung tipe: velg jari-jari memakai tromol, velg racing memakai cakram.')),
  'Honda|MegaPro': spec(
    changed('carburetor', 2013, 'fi', 2015, 'MegaPro injeksi dirilis Januari 2014; tahun 2014 ada versi karburator dan injeksi.'),
    DISC,
    { periods: [{ until: 2009, value: 'drum' }, { from: 2015, value: 'disc' }], note: 'New MegaPro 2010-2014: velg racing memakai cakram belakang, velg jari-jari tromol.' },
  ),
  'Honda|GL Pro': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|GL Max': spec(CARB, FRONT_VARIANT, DRUM),
  'Honda|Sonic 150R': spec(FI, DISC, DISC),
  'Yamaha|YZF-R15': spec(FI, DISC, DISC),
  'Yamaha|MT-15': spec(FI, DISC, DISC),
  'Yamaha|V-Ixion': spec(FI, DISC, changed('drum', 2012, 'disc', 2014, 'Vixion Lightning (2013) memakai cakram belakang; tahun 2013 ada model lama bertromol.')),
  'Yamaha|XSR 155': spec(FI, DISC, DISC),
  'Yamaha|WR155R': spec(FI, DISC, DISC),
  'Yamaha|YZF-R25': spec(FI, DISC, DISC),
  'Yamaha|MT-25': spec(FI, DISC, DISC),
  'Yamaha|MX King 150': spec(FI, DISC, DISC),
  'Yamaha|Scorpio Z': spec(CARB, DISC, DRUM),
  'Yamaha|Byson': spec(changed('carburetor', 2014, 'fi', 2016, 'Byson FI dirilis 2015; tahun 2015 ada versi karburator dan injeksi.'), DISC, DRUM),
  'Yamaha|Vixion (lama)': spec(FI, DISC, DRUM),
  'Yamaha|Jupiter MX 135': spec(CARB, DISC, userPicks('Data rem belakang per tipe belum pasti.')),
  'Suzuki|Satria F150': spec(FI, DISC, DISC),
  'Suzuki|GSX-R150': spec(FI, DISC, DISC),
  'Suzuki|GSX-S150': spec(FI, DISC, DISC),
  'Suzuki|Thunder 125': spec(CARB, DISC, DRUM),
  'Suzuki|Satria F150 (karburator)': spec(CARB, DISC, DISC),
  'Kawasaki|Ninja 250': spec(changed('carburetor', 2011, 'fi', 2013, 'Ninja 250 FI dirilis 2012; tahun 2012 ada versi karburator dan injeksi.'), DISC, DISC),
  'Kawasaki|KLX 150': spec({ periods: [{ until: 2025, value: 'carburetor' }], note: 'Belum ada data sistem bahan bakar model terbaru.' }, DISC, DISC),
  'Kawasaki|KLX 230': spec(FI, DISC, DISC),
  'Kawasaki|W175': spec(
    { periods: [{ until: 2023, value: 'carburetor' }], note: 'Sejak 2024 ada W175L injeksi; W175 karburator tetap dijual.' },
    DISC,
    { periods: [{ until: 2023, value: 'drum' }], note: 'Sejak 2024 ada W175L dengan spesifikasi rem berbeda.' },
  ),
  'Kawasaki|Ninja 250 (karburator)': spec(CARB, DISC, DISC),
  'Kawasaki|D-Tracker 150': spec(CARB, DISC, DISC),
};

const MODEL_SPECS: Record<string, ModelSpec> = { ...NON_CLUTCH_MODEL_SPECS, ...CLUTCH_MODEL_SPECS };

const key = (brand: string, model: string) => `${brand.trim().toLowerCase()}|${model.trim().toLowerCase()}`;
const normalizedKey = (k: string) => {
  const [brand, model] = k.split('|');
  return key(brand, model);
};
const BY_KEY = new Map(Object.entries(MODEL_SPECS).map(([k, v]) => [normalizedKey(k), v]));
const CABLE_CLUTCH = new Set(Object.keys(CLUTCH_MODEL_SPECS).map(normalizedKey));

export interface ResolvedSpecs {
  /** True when the model is in the table: a null fact is then the user's choice, never filled from elsewhere. */
  covered: boolean;
  fuelSystem: string | null;
  frontBrakeType: string | null;
  rearBrakeType: string | null;
  /** 'cable' for the kopling models in the table; not a user-editable fact (no model offers a choice). */
  clutchType: string | null;
  /** Why a fact is left to the user, by fact. */
  notes: Partial<Record<SpecFact, string>>;
}

export function modelSpecKeys(): string[] { return Object.keys(MODEL_SPECS); }

export function resolveModelSpecs(brand?: string | null, model?: string | null, year?: number | null): ResolvedSpecs {
  const found = brand && model ? BY_KEY.get(key(brand, model)) : undefined;
  const result: ResolvedSpecs = { covered: !!found, fuelSystem: null, frontBrakeType: null, rearBrakeType: null, clutchType: null, notes: {} };
  if (!found) return result;
  if (CABLE_CLUTCH.has(key(brand!, model!))) result.clutchType = 'cable';
  for (const fact of SPEC_FACTS) {
    const { periods, note } = found[fact];
    const period = periods.find((p) =>
      (p.from === undefined || (year != null && year >= p.from)) && (p.until === undefined || (year != null && year <= p.until)));
    result[fact] = period?.value ?? null;
    if (!period && note) result.notes[fact] = note;
  }
  return result;
}

/** Overrides the facts the table fixes for this model and year; leaves the others as given. */
export function withModelSpecs<T extends Partial<Record<SpecFact, string | null>>>(data: T, specs: ResolvedSpecs): T {
  const out = { ...data };
  for (const fact of SPEC_FACTS) {
    const value = specs[fact];
    if (value) (out as Record<SpecFact, string | null>)[fact] = value;
  }
  return out;
}
