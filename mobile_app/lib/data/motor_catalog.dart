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

// Data placeholder sementara (akan ditambah/diperbarui oleh pengguna)
const motorModelsByBrandAndCategory = {
  'Honda': {
    'matic': ['Beat', 'BeAT Street', 'Genio', 'Vario 125', 'Vario 160', 'Scoopy', 'PCX 160', 'ADV 160', 'Stylo 160'],
    'manual_non_clutch': ['Supra X 125', 'Supra Fit', 'Revo X'],
    'manual_clutch': ['CB150R', 'CBR150R', 'CRF150L', 'CB150X', 'CBR250RR', 'Verza 150'],
  },
  'Yamaha': {
    'matic': ['Mio M3', 'Mio Z', 'Fino 125', 'Soul GT', 'Lexi LX 155', 'Nmax', 'Aerox 155', 'Xmax Connected', 'Gear 125', 'Fazzio', 'Grand Filano'],
    'manual_non_clutch': ['Jupiter Z1', 'Vega Force'],
    'manual_clutch': ['V-Ixion', 'YZF-R15', 'YZF-R25', 'MT-15', 'WR155R', 'XSR 155'],
  },
  'Suzuki': {
    'matic': ['Address FI', 'Nex II', 'Nex Crossover', 'Burgman Street 125EX'],
    'manual_non_clutch': ['Smash Fi'],
    'manual_clutch': ['GSX-R150', 'GSX-S150', 'Satria F150', 'V-Strom 250SX', 'Thunder 125'],
  },
  'Kawasaki': {
    'matic': ['J125', 'J300'],
    'manual_non_clutch': ['Barako 175'],
    'manual_clutch': ['Ninja 150 RR', 'Ninja 250', 'ZX-25R', 'KLX 150', 'W175', 'Vulcan S', 'Versys-X 250'],
  },
};
