import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/ui/component_screens.dart';
import 'package:motor_intelligence_mobile/ui/diagnostic_screens.dart';

void main() {
  test('a component shows the most worn schedule and why', () {
    final status = ComponentStatus.fromJson({
      'componentId': 'c1', 'code': 'brakes', 'name': 'Rem', 'status': 'good', 'statusLabel': 'Baik',
      'intervalPercent': 60,
      'schedules': [
        {'task': 'inspect', 'ridingWear': {'extraKm': 4, 'maxFactor': 2, 'reasons': ['turunan']}},
        {'task': 'replace', 'ridingWear': {'extraKm': 12, 'maxFactor': 1.5, 'reasons': ['macet', 'turunan']}},
      ],
    });
    expect(status.ridingWear?.extraKm, 12);
    expect(ridingWearNote(status.ridingWear!), startsWith('Termasuk +12 km keausan karena macet dan turunan'));
  });

  test('no note when riding added nothing', () {
    final status = ComponentStatus.fromJson({
      'componentId': 'c1', 'code': 'tires', 'name': 'Ban', 'status': 'good', 'statusLabel': 'Baik',
      'schedules': [{'task': 'replace', 'ridingWear': {'extraKm': 0, 'maxFactor': 1.67, 'reasons': []}}],
    });
    expect(status.ridingWear, isNull);
  });

  test('riding pattern lines on a diagnosis result', () {
    final lines = ridingContextLines({
      'trips': 12, 'kmPerDay': 8.5, 'lancarPercent': 30, 'padatPercent': 20, 'macetPercent': 50,
      'shortStopsPer10Km': 4.2, 'uphillKm': 3, 'downhillKm': 2.5, 'partExtraKm': 40, 'partWearReasons': ['macet'],
    });
    expect(lines, [
      '12 perjalanan, rata-rata 8,5 km/hari',
      'Lancar 30% · padat 20% · macet 50%',
      'Berhenti sebentar 4,2× per 10 km',
      'Tanjakan 3 km · turunan 2,5 km',
      'Jadwal komponen ini dihitung +40 km lebih aus karena macet',
      'Dipakai sebagai latar belakang, bukan bukti kerusakan.',
    ]);
    expect(ridingContextLines({'trips': 3, 'uphillKm': null, 'downhillKm': null}).any((l) => l.startsWith('Tanjakan')), isFalse);
  });
}
