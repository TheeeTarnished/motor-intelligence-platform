class MotorCategory {
  const MotorCategory({required this.code, required this.label});
  final String code;
  final String label;
}

const motorBrands = ['Honda', 'Yamaha', 'Suzuki', 'Kawasaki'];

const motorCategories = [
  MotorCategory(
    code: 'matic',
    label: 'Motor Otomatis (Matic)',
  ),
  MotorCategory(
    code: 'manual_non_clutch',
    label: 'Sepeda Motor Manual Tanpa Kopling Tangan',
  ),
  MotorCategory(
    code: 'manual_clutch',
    label: 'Sepeda Motor Manual Dengan Kopling Tangan',
  ),
];

/// Injeksi / karburator (decision H); filled from the maintenance data when the source states it.
const fuelSystemLabels = {'fi': 'Injeksi (FI)', 'carburetor': 'Karburator'};

/// Rem cakram / tromol (decision I); some maintenance tasks depend on it.
const brakeTypeLabels = {'disc': 'Cakram', 'drum': 'Tromol'};

/// Models listed in the maintenance sources (docs/sources): matic, bebek, and motor kopling.
/// A model outside the sources is not offered, because no schedule can be computed for it.
const motorModelsByBrandAndCategory = {
  'Honda': {
    'matic': ['Beat', 'BeAT Street', 'Genio', 'Vario 125', 'Vario 160', 'Scoopy', 'PCX 160', 'ADV 160', 'Stylo 160'],
    'manual_non_clutch': [
      'Supra X 125', 'Revo X', 'Revo Fit', 'Super Cub C125', 'CT125',
      'Supra', 'Supra Fit', 'Supra X (karburator)', 'Kharisma', 'Grand', 'Astrea', 'Blade', 'Revo (lama)',
    ],
    'manual_clutch': [
      'CB150R', 'CBR150R', 'Verza 150', 'CB150X', 'CRF150L', 'CBR250RR', 'Supra GTR 150',
      'Tiger', 'MegaPro', 'GL Pro', 'GL Max', 'Sonic 150R',
    ],
  },
  'Yamaha': {
    'matic': ['Mio M3', 'Lexi LX 155', 'Nmax', 'Aerox 155', 'Gear 125', 'Fazzio', 'Grand Filano'],
    'manual_non_clutch': ['Jupiter Z1', 'Vega Force', 'Jupiter Z', 'Vega R', 'Vega ZR', 'Crypton'],
    'manual_clutch': [
      'YZF-R15', 'MT-15', 'V-Ixion', 'XSR 155', 'WR155R', 'YZF-R25', 'MT-25', 'MX King 150',
      'Scorpio Z', 'Byson', 'Vixion (lama)', 'Jupiter MX 135',
    ],
  },
  'Suzuki': {
    'matic': ['Address FI', 'Nex II', 'Nex Crossover', 'Burgman Street 125EX'],
    'manual_non_clutch': ['Shogun 110', 'Shogun 125', 'Smash'],
    'manual_clutch': ['Satria F150', 'GSX-R150', 'GSX-S150', 'Thunder 125', 'Satria F150 (karburator)'],
  },
  'Kawasaki': {
    'manual_non_clutch': ['Kaze', 'Blitz'],
    'manual_clutch': ['Ninja 250', 'KLX 150', 'KLX 230', 'W175', 'Ninja 250 (karburator)', 'D-Tracker 150'],
  },
};

/// Years a model was sold in Indonesia: first year on sale, and the last production year for
/// discontinued models (null = still sold). Researched 2026-12-04 from AHM/YIMM/SIS/KMI launch
/// news (sources listed in docs/data/tahun-model-motor.md).
class ModelYears {
  const ModelYears(this.from, [this.until]);
  final int from;
  final int? until;

  /// Discontinued models were often sold from stock and registered the following year.
  static const stockYears = 1;

  int lastYear(int currentYear) => until == null ? currentYear + 1 : until! + stockYears;

  bool allows(int year, int currentYear) => year >= from && year <= lastYear(currentYear);

  List<int> years(int currentYear) => [for (var y = lastYear(currentYear); y >= from; y--) y];

  String describe() => until == null ? 'dijual sejak $from' : 'dijual $from–$until';
}

const modelYears = <String, ModelYears>{
  // Honda matic
  'Honda|Beat': ModelYears(2008),
  'Honda|BeAT Street': ModelYears(2016),
  'Honda|Genio': ModelYears(2019),
  'Honda|Vario 125': ModelYears(2012),
  'Honda|Vario 160': ModelYears(2022),
  'Honda|Scoopy': ModelYears(2010),
  'Honda|PCX 160': ModelYears(2021),
  'Honda|ADV 160': ModelYears(2022),
  'Honda|Stylo 160': ModelYears(2024),
  // Yamaha matic
  'Yamaha|Mio M3': ModelYears(2014),
  'Yamaha|Lexi LX 155': ModelYears(2024),
  'Yamaha|Nmax': ModelYears(2015),
  'Yamaha|Aerox 155': ModelYears(2016),
  'Yamaha|Gear 125': ModelYears(2020),
  'Yamaha|Fazzio': ModelYears(2022),
  'Yamaha|Grand Filano': ModelYears(2023),
  // Suzuki matic
  'Suzuki|Address FI': ModelYears(2014),
  'Suzuki|Nex II': ModelYears(2018),
  'Suzuki|Nex Crossover': ModelYears(2020),
  'Suzuki|Burgman Street 125EX': ModelYears(2023),
  // Honda bebek
  'Honda|Supra X 125': ModelYears(2005),
  'Honda|Revo X': ModelYears(2017),
  'Honda|Revo Fit': ModelYears(2010),
  'Honda|Super Cub C125': ModelYears(2018),
  'Honda|CT125': ModelYears(2020),
  'Honda|Supra': ModelYears(1997, 2001),
  'Honda|Supra Fit': ModelYears(2003, 2010),
  'Honda|Supra X (karburator)': ModelYears(2001, 2013),
  'Honda|Kharisma': ModelYears(2002, 2006),
  'Honda|Grand': ModelYears(1991, 2002),
  'Honda|Astrea': ModelYears(1980, 2002),
  'Honda|Blade': ModelYears(2008, 2018),
  'Honda|Revo (lama)': ModelYears(2007, 2016),
  // Yamaha bebek
  'Yamaha|Jupiter Z1': ModelYears(2012),
  'Yamaha|Vega Force': ModelYears(2015),
  'Yamaha|Jupiter Z': ModelYears(2003, 2013),
  'Yamaha|Vega R': ModelYears(2003, 2010),
  'Yamaha|Vega ZR': ModelYears(2010, 2015),
  'Yamaha|Crypton': ModelYears(1997, 1999),
  // Suzuki bebek
  'Suzuki|Shogun 110': ModelYears(1996, 2004),
  'Suzuki|Shogun 125': ModelYears(2004, 2016),
  'Suzuki|Smash': ModelYears(2002, 2018),
  // Kawasaki bebek
  'Kawasaki|Kaze': ModelYears(1995, 2005),
  'Kawasaki|Blitz': ModelYears(1997, 2010),
  // Honda kopling
  'Honda|CB150R': ModelYears(2012),
  'Honda|CBR150R': ModelYears(2002),
  'Honda|Verza 150': ModelYears(2013),
  'Honda|CB150X': ModelYears(2021),
  'Honda|CRF150L': ModelYears(2017),
  'Honda|CBR250RR': ModelYears(2016),
  'Honda|Supra GTR 150': ModelYears(2016),
  'Honda|Tiger': ModelYears(1993, 2014),
  'Honda|MegaPro': ModelYears(1999, 2018),
  'Honda|GL Pro': ModelYears(1985, 1999),
  'Honda|GL Max': ModelYears(1985, 2003),
  'Honda|Sonic 150R': ModelYears(2015),
  // Yamaha kopling
  'Yamaha|YZF-R15': ModelYears(2014),
  'Yamaha|MT-15': ModelYears(2019),
  'Yamaha|V-Ixion': ModelYears(2007),
  'Yamaha|XSR 155': ModelYears(2019),
  'Yamaha|WR155R': ModelYears(2019),
  'Yamaha|YZF-R25': ModelYears(2014),
  'Yamaha|MT-25': ModelYears(2015),
  'Yamaha|MX King 150': ModelYears(2015),
  'Yamaha|Scorpio Z': ModelYears(2005, 2015),
  'Yamaha|Byson': ModelYears(2010, 2019),
  'Yamaha|Vixion (lama)': ModelYears(2007, 2012),
  'Yamaha|Jupiter MX 135': ModelYears(2005, 2015),
  // Suzuki kopling
  'Suzuki|Satria F150': ModelYears(2016),
  'Suzuki|GSX-R150': ModelYears(2017),
  'Suzuki|GSX-S150': ModelYears(2017),
  'Suzuki|Thunder 125': ModelYears(2004, 2015),
  'Suzuki|Satria F150 (karburator)': ModelYears(2004, 2016),
  // Kawasaki kopling
  'Kawasaki|Ninja 250': ModelYears(2008),
  'Kawasaki|KLX 150': ModelYears(2009),
  'Kawasaki|KLX 230': ModelYears(2019),
  'Kawasaki|W175': ModelYears(2017),
  'Kawasaki|Ninja 250 (karburator)': ModelYears(2008, 2013),
  'Kawasaki|D-Tracker 150': ModelYears(2009, 2023),
};

ModelYears? yearsFor(String? brand, String? model) =>
    brand == null || model == null ? null : modelYears['$brand|$model'];
