import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/motor_catalog.dart';

void main() {
  test('catalog offers exactly the models covered by the maintenance sources', () {
    final sourced = <String>{};
    for (final name in ['matic', 'bebek', 'kopling']) {
      final file = File('../docs/data/$name-maintenance-v1.json');
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final m in json['models'] as List) {
        sourced.add('${json['vehicleCategory']}|${m['brand']}|${m['model']}');
      }
    }
    final offered = <String>{
      for (final brand in motorModelsByBrandAndCategory.entries)
        for (final category in brand.value.entries)
          for (final model in category.value) '${category.key}|${brand.key}|$model',
    };
    expect(offered.difference(sourced), isEmpty, reason: 'offered but not in any source');
    expect(sourced.difference(offered), isEmpty, reason: 'in a source but not offered');
  });

  test('motor facts and missing-fact notes are parsed', () {
    final motor = Motorcycle.fromJson({'id': 'm', 'brand': 'Honda', 'model': 'Supra X 125', 'fuelSystem': 'fi', 'frontBrakeType': 'disc', 'rearBrakeType': 'drum'});
    expect([motor.fuelSystem, motor.frontBrakeType, motor.rearBrakeType], ['fi', 'disc', 'drum']);
    final note = MaintenanceSchedule.fromJson({'component': {'name': 'Kampas rem depan'}, 'missingFacts': ['jenis rem depan']});
    expect(note.missingFacts, ['jenis rem depan']);
    expect(fuelSystemLabels['fi'], 'Injeksi (FI)');
  });

  test('every catalog model has its sale years, and the year rule is enforced', () {
    for (final brand in motorModelsByBrandAndCategory.entries) {
      for (final models in brand.value.values) {
        for (final model in models) {
          expect(yearsFor(brand.key, model), isNotNull, reason: '${brand.key} $model has no years');
        }
      }
    }
    expect(modelYears.length, 79);
    final stylo = yearsFor('Honda', 'Stylo 160')!;
    expect(stylo.allows(2023, 2026), isFalse);
    expect(stylo.allows(2024, 2026), isTrue);
    expect(stylo.years(2026), [2027, 2026, 2025, 2024]);
    final kaze = yearsFor('Kawasaki', 'Kaze')!;
    expect(kaze.allows(2006, 2026), isTrue, reason: 'stock sold the year after production ends');
    expect(kaze.allows(2007, 2026), isFalse);
    expect(kaze.describe(), 'dijual 1995–2005');
  });
}
