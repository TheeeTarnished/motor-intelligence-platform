import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/motor_catalog.dart';
import 'package:motor_intelligence_mobile/data/motor_images.dart';

Motorcycle _motor(String brand, String model, String? category) =>
    Motorcycle(id: 'm', brand: brand, model: model, category: category);

void main() {
  test('image follows the final brand > category > model choice', () {
    expect(motorImageFor(_motor('Honda', 'Vario 125', 'matic')), 'assets/images/models/honda_vario_125.png');
    expect(motorImageFor(_motor('Yamaha', 'Nmax', 'matic')), 'assets/images/models/yamaha_nmax.png');
    expect(motorImageFor(_motor('Suzuki', 'GSX-R150', 'manual_clutch')), 'assets/images/models/suzuki_gsx_r150.png');
  });

  test('models without a catalog photo fall back to the same brand and category', () {
    expect(motorImageFor(_motor('Honda', 'Supra Fit', 'manual_non_clutch')), 'assets/images/models/honda_supra_x_125.png');
    expect(motorImageFor(_motor('Kawasaki', 'ZX-25R', 'manual_clutch')), 'assets/images/models/kawasaki_ninja_250.png');
    expect(motorImageFor(_motor('Kawasaki', 'J125', 'matic')), startsWith('assets/images/models/'));
    expect(motorImageFor(_motor('Merek Lain', 'X', null)), defaultMotorImage);
  });

  test('every catalog model resolves to an image file that exists', () {
    for (final brand in motorModelsByBrandAndCategory.entries) {
      for (final category in brand.value.entries) {
        for (final model in category.value) {
          final asset = motorImageFor(_motor(brand.key, model, category.key));
          expect(File(asset).existsSync(), isTrue, reason: '${brand.key} $model -> $asset');
        }
      }
    }
  });
}
