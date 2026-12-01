import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/data/models.dart';

void main() {
  test('schedule overview parses unreliable response with message', () {
    final overview = ScheduleOverview.fromJson({
      'reliable': false,
      'usageProfile': 'flood',
      'message': 'Belum ada data bersumber untuk motor ini.',
      'schedules': [],
    });
    expect(overview.reliable, isFalse);
    expect(overview.message, contains('Belum ada data bersumber'));
    expect(overview.usageProfile, 'flood');
    expect(overview.schedules, isEmpty);
  });

  test('schedule parses source, condition, and usage profile fields', () {
    final overview = ScheduleOverview.fromJson({
      'reliable': true,
      'usageProfile': 'flood',
      'schedules': [
        {
          'id': 's1',
          'ruleId': 'r1',
          'dueStatus': 'upcoming',
          'dueOdometer': 16000,
          'conditionPercent': 62,
          'remainingKm': 2400,
          'remainingDays': 40,
          'usageCondition': 'flood',
          'usageProfileApplied': true,
          'source': {'reference': 'Buku Pedoman', 'version': '2024', 'note': 'hal. 45'},
          'rule': {
            'id': 'r1',
            'componentId': 'c1',
            'component': {'id': 'c1', 'code': 'engine-oil', 'name': 'Oli mesin'},
          },
          'lastRecord': {'performedAt': '2026-10-01T00:00:00.000Z', 'odometerValue': 12000},
        },
      ],
    });
    final s = overview.schedules.single;
    expect(s.title, 'Oli mesin');
    expect(s.componentId, 'c1');
    expect(s.componentCode, 'engine-oil');
    expect(s.sourceVersion, '2024');
    expect(s.sourceNote, 'hal. 45');
    expect(s.conditionPercent, 62);
    expect(s.remainingKm, 2400);
    expect(s.usageProfileApplied, isTrue);
    expect(s.lastServiceOdometer, 12000);
  });

  test('maintenance record parses Prisma decimal cost strings and photo count', () {
    final record = MaintenanceRecord.fromJson({
      'id': 'r',
      'type': 'replacement',
      'cost': '150000',
      '_count': {'photos': 3},
      'items': [],
    });
    expect(record.cost, 150000);
    expect(record.photoCount, 3);
  });

  test('cost summary, checklist, share link, and motorcycle usage profile parse', () {
    final cost = CostSummary.fromJson({
      'total': 200000,
      'recordCount': 3,
      'pricedRecordCount': 2,
      'byMonth': [{'month': '2026-03', 'total': 150000}],
      'byYear': [{'year': '2026', 'total': 200000}],
      'byType': [{'type': 'maintenance', 'total': 50000}],
      'estimate': {'averagePerMonth': 50000, 'monthsCovered': 4},
    });
    expect(cost.byMonth.single.label, '2026-03');
    expect(cost.averagePerMonth, 50000);

    final checklist = WeeklyChecklist.fromJson({
      'items': [{'code': 'tires', 'label': 'Ban', 'guidance': 'Cek tekanan'}],
      'isDue': true,
      'lastResult': {'items': [{'itemName': 'Ban', 'result': 'needs_attention'}]},
    });
    expect(checklist.items.single.code, 'tires');
    expect(checklist.lastResults['Ban'], 'needs_attention');

    final link = ShareLink.fromJson({'id': 'l', 'expiresAt': '2026-12-31T00:00:00.000Z', 'token': 't', 'path': '/api/v1/public/service-history/t'});
    expect(link.active, isTrue);
    expect(link.path, endsWith('/t'));

    expect(Motorcycle.fromJson({'id': 'm', 'brand': 'Honda', 'model': 'Vario', 'usageProfile': 'commercial'}).usageProfile, 'commercial');
    expect(usageProfileLabel('flood'), 'Sering melewati banjir');
  });
}
