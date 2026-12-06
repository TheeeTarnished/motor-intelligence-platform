import 'motor_catalog.dart';
import 'models.dart';

/// Catalog photos bundled in `assets/images/models/` (official brand catalog images,
/// academic use only). File name = slug of "Brand|Model", e.g. `honda_vario_125.png`.
const _modelImages = {
  'honda_adv_160', 'honda_beat', 'honda_beat_street', 'honda_genio', 'honda_cb150r', 'honda_cb150x', 'honda_cbr150r',
  'honda_cbr250rr', 'honda_crf150l', 'honda_pcx_160', 'honda_revo_x', 'honda_scoopy',
  'honda_stylo_160', 'honda_supra_x_125', 'honda_vario_125', 'honda_vario_160', 'honda_verza_150',
  'kawasaki_klx_150', 'kawasaki_ninja_250', 'kawasaki_versys_x_250', 'kawasaki_vulcan_s', 'kawasaki_w175',
  'suzuki_address_fi', 'suzuki_burgman_street_125ex', 'suzuki_gsx_r150', 'suzuki_gsx_s150',
  'suzuki_nex_crossover', 'suzuki_nex_ii', 'suzuki_satria_f150', 'suzuki_v_strom_250sx',
  'yamaha_aerox_155', 'yamaha_fazzio', 'yamaha_grand_filano', 'yamaha_fino_125', 'yamaha_gear_125', 'yamaha_jupiter_z1', 'yamaha_lexi_lx_155',
  'yamaha_mio_m3', 'yamaha_mt_15', 'yamaha_nmax', 'yamaha_v_ixion', 'yamaha_vega_force',
  'yamaha_wr155r', 'yamaha_xmax_connected', 'yamaha_xsr_155', 'yamaha_yzf_r15', 'yamaha_yzf_r25',
};

const defaultMotorImage = 'assets/images/motorcycles/motorcycle_01.png';

String motorImageSlug(String brand, String model) => '$brand|$model'
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');

String? _asset(String brand, String model) {
  final slug = motorImageSlug(brand, model);
  return _modelImages.contains(slug) ? 'assets/images/models/$slug.png' : null;
}

/// Image for the user's final choice (brand > category > model). When that exact model has
/// no catalog photo, show another model of the same brand and category, then any brand in
/// that category, so the silhouette at least matches what the user owns.
String motorImageFor(Motorcycle motor) {
  final exact = _asset(motor.brand, motor.model);
  if (exact != null) return exact;
  final category = motor.category;
  if (category == null) return defaultMotorImage;
  final sameBrand = motorModelsByBrandAndCategory[motor.brand]?[category] ?? const <String>[];
  for (final model in sameBrand) {
    final asset = _asset(motor.brand, model);
    if (asset != null) return asset;
  }
  for (final entry in motorModelsByBrandAndCategory.entries) {
    for (final model in entry.value[category] ?? const <String>[]) {
      final asset = _asset(entry.key, model);
      if (asset != null) return asset;
    }
  }
  return defaultMotorImage;
}
