import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:motor_intelligence_mobile/data/api_client.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/motor_repository.dart';
import 'package:motor_intelligence_mobile/data/token_store.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
import 'package:motor_intelligence_mobile/ui/app_theme.dart';
import 'package:motor_intelligence_mobile/ui/component_screens.dart';
import 'package:motor_intelligence_mobile/ui/maintenance_screens.dart';
import 'package:motor_intelligence_mobile/ui/motor_dashboard.dart';

class _NoTokens implements TokenStore {
  @override
  Future<String?> readAccessToken() async => null;
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {}
  @override
  Future<void> clear() async {}
}

const _motor = Motorcycle(id: 'm1', brand: 'Honda', model: 'Vario 125', category: 'matic', productionYear: 2023, odometerKm: 12500);

Map<String, dynamic> _item(String ruleId, String compId, String code, String name, String group, String task, String label, String status,
        {int? kmMin, int? kmMax, int? remaining, Map<String, dynamic>? last}) => {
      'ruleId': ruleId, 'componentId': compId, 'task': task, 'taskLabel': label, 'status': status, 'dueStatus': status,
      'component': {'id': compId, 'code': code, 'name': name, 'group': group, 'description': 'Fungsi $name.'},
      'interval': {'kmMin': kmMin, 'kmMax': kmMax}, 'remainingKm': remaining, 'signs': 'Tanda $name',
      'dueOdometer': last == null || kmMin == null ? null : (last['odometerValue'] as int) + kmMin,
      'overdueOdometer': last == null || kmMax == null ? null : (last['odometerValue'] as int) + kmMax,
      'lastService': last,
      'source': {'reference': 'Panduan Servis Motor Matic', 'version': '2026-12-04', 'note': 'Tingkat 1'},
    };

final _schedules = ScheduleOverview.fromJson({
  'reliable': true, 'coverage': 'covered', 'category': 'matic', 'coolingType': 'liquid',
  'source': {'reference': 'Panduan Servis Motor Matic', 'version': '2026-12-04'},
  'schedules': [
    _item('r-oil', 'c-oil', 'engine-oil', 'Oli mesin', 'Mesin', 'replace', 'Ganti', 'overdue', kmMin: 2000, kmMax: 4000, remaining: -500,
        last: {'recordId': 'rec1', 'performedAt': '2026-06-01T00:00:00.000Z', 'odometerValue': 8000}),
    _item('r-gear', 'c-gear', 'final-drive-oil', 'Oli gardan', 'CVT & transmisi', 'replace', 'Ganti', 'due', kmMin: 8000, kmMax: 10000, remaining: 1500,
        last: {'recordId': 'rec0', 'performedAt': '2026-01-01T00:00:00.000Z', 'odometerValue': 4000}),
    _item('r-belt', 'c-belt', 'v-belt', 'V-belt', 'CVT & transmisi', 'replace', 'Ganti', 'upcoming', kmMin: 20000, kmMax: 25000, remaining: 11500,
        last: {'recordId': 'rec0', 'performedAt': '2026-01-01T00:00:00.000Z', 'odometerValue': 4000}),
    _item('r-cool', 'c-cool', 'cooling-system', 'Air radiator (coolant)', 'Pendingin', 'replace', 'Ganti', 'unknown', kmMin: 20000, kmMax: 24000),
  ],
  'symptomChecks': [_item('r-seal', 'c-seal', 'seals', 'Seal-seal', 'Roda & suspensi', 'replace', 'Ganti', 'none')..remove('status')..remove('dueStatus')],
  'notes': [],
});

final _notCovered = ScheduleOverview.fromJson({
  'reliable': false, 'coverage': 'category_without_data', 'category': 'manual_clutch',
  'message': 'Data perawatan untuk motor kopling belum tersedia, jadi jadwal servis belum dapat dihitung.', 'schedules': [],
});

Map<String, dynamic> _status(String id, String code, String name, String group, String status, String label, int? priority,
        {int? condition, int? interval, int? remainingKm, String? nextTask, String? recommendation, Map<String, dynamic>? inspection, bool diagnosable = false}) => {
      'componentId': id, 'code': code, 'name': name, 'group': group, 'description': 'Fungsi $name.',
      'status': status, 'statusLabel': label, 'priority': priority, 'reasons': const <String>[],
      'conditionPercent': condition, 'conditionBasis': condition == null ? null : 'inspeksi 2026-12-01 di 12.000 km: skor gejala 58%',
      'intervalPercent': interval, 'remainingKm': remainingKm,
      'nextTask': nextTask == null ? null : {'task': nextTask, 'label': 'Ganti', 'status': 'overdue'},
      'recommendation': recommendation, 'inspection': inspection, 'diagnosable': diagnosable, 'signs': 'Tanda $name',
      'schedules': [
        if (interval != null) {'taskLabel': 'Ganti', 'interval': {'kmMin': 2000, 'kmMax': 4000}, 'source': {'reference': 'Panduan Servis Motor Matic', 'version': '2026-12-04'}},
      ],
    };

final _componentStatus = {
  'reliable': true, 'currentOdometer': 12500,
  'components': [
    _status('c-brake', 'brakes', 'Sistem rem', 'Rem', 'replace', 'Perlu Diganti', 1, condition: 25, diagnosable: true,
        recommendation: 'Segera periksakan sistem rem ke bengkel.',
        inspection: {'sessionId': 'd1', 'completedAt': '2026-12-01T08:00:00.000Z', 'odometerValue': 12000, 'symptomPercent': 25,
          'possibleSymptoms': [{'name': 'Pengereman kurang pakem', 'evidence': ['Dari jawaban Anda: Ya']}]}),
    _status('c-oil', 'engine-oil', 'Oli mesin', 'Mesin', 'overdue', 'Terlambat Servis', 2, interval: 0, remainingKm: -500, nextTask: 'replace',
        recommendation: 'Jadwal ganti oli mesin sudah terlewat.', diagnosable: true),
    _status('c-belt', 'v-belt', 'V-belt', 'CVT & transmisi', 'good', 'Baik', null, interval: 46, remainingKm: 11500),
    _status('c-seal', 'seals', 'Seal-seal', 'Roda & suspensi', 'as_needed', 'Saat ada gejala', null),
  ],
};

class _FakeRepo extends MotorRepository {
  _FakeRepo(this.overview) : super(ApiClient(tokenStore: _NoTokens()));
  final ScheduleOverview overview;

  @override
  Future<List<Motorcycle>> motorcycles() async => [_motor];
  @override
  Future<Motorcycle> motorcycle(String id) async => _motor;
  @override
  Future<ScheduleOverview> scheduleOverview(String id) async => overview;
  @override
  Future<WeeklyChecklist> weeklyChecklist(String id) async => WeeklyChecklist.fromJson({
    'isDue': true,
    'items': [
      {'code': 'tires', 'label': 'Ban', 'guidance': 'Cek tekanan'},
      {'code': 'lights', 'label': 'Lampu', 'guidance': 'Cek lampu'},
    ],
  });
  @override
  Future<List<AppNotification>> notifications() async => const [];
  @override
  Future<CostSummary> costSummary(String id) async => CostSummary.fromJson({
    'total': 200000, 'recordCount': 2, 'pricedRecordCount': 2,
    'byMonth': [{'month': '2026-03', 'total': 150000}], 'byYear': [{'year': '2026', 'total': 200000}],
    'byType': [{'type': 'replacement', 'total': 150000}], 'estimate': {'averagePerMonth': 20000, 'monthsCovered': 10},
  });
  @override
  Future<List<ShareLink>> shareLinks(String id) async => const [];
  @override
  Future<List<MaintenanceRecord>> maintenanceRecords(String id) async => [
    MaintenanceRecord.fromJson({
      'id': 'rec1', 'type': 'replacement', 'performedAt': '2026-06-01T00:00:00.000Z', 'odometerValue': 8000, 'cost': '85000',
      'items': [{'componentId': 'c-oil', 'task': 'replace', 'itemName': 'Ganti oli mesin', 'action': 'replace'}],
    }),
  ];
  @override
  Future<ComponentStatusOverview> componentStatus(String id) async => ComponentStatusOverview.fromJson(_componentStatus);
  @override
  Future<List<ComponentHistoryEntry>> componentHistory(String motorcycleId, String componentId) async => [
    ComponentHistoryEntry.fromJson({'kind': 'service', 'id': 'rec1', 'date': '2026-06-01T00:00:00.000Z', 'odometerValue': 8000, 'title': 'Ganti oli mesin', 'cost': '85000'}),
    ComponentHistoryEntry.fromJson({'kind': 'inspection', 'id': 'd1', 'date': '2026-05-01T00:00:00.000Z', 'odometerValue': 7000, 'symptomPercent': 58, 'verdictLabel': 'Masih bisa dipakai, tapi sudah layak diganti'}),
  ];
  @override
  Future<List<DiagnosticCatalogComponent>> diagnosticComponents({String? driveType, String? coolingType}) async => const [
    DiagnosticCatalogComponent(id: 'c1', code: 'engine-oil', name: 'Oli mesin', category: 'engine'),
    DiagnosticCatalogComponent(id: 'c2', code: 'brakes', name: 'Sistem rem', category: 'safety'),
    DiagnosticCatalogComponent(id: 'c3', code: 'chain-gears', name: 'Rantai dan gear', category: 'drivetrain'),
    DiagnosticCatalogComponent(id: 'c4', code: 'battery', name: 'Aki', category: 'electrical'),
  ];
  @override
  Future<List<Map<String, dynamic>>> diagnosticHistory() async => [
    {
      'id': 'd1', 'motorcycleId': 'm1', 'componentId': 'c2', 'completedAt': '2026-11-30T08:30:00.000Z',
      'result': {
        'conditionPercent': 62, 'verdict': 'replace_soon', 'summary': 'Kampas rem mulai menipis.',
        'recommendation': 'Periksa dan ganti kampas rem depan.', 'aiExplanation': true,
        'possibleSymptomsJson': [{'name': 'Ketebalan kampas rem menipis', 'evidence': []}],
      },
    },
  ];
}

Future<void> _pump(WidgetTester tester, Widget screen, {ScheduleOverview? overview, ThemeData? theme}) async {
  await initializeDateFormatting('id_ID');
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      tokenStoreProvider.overrideWithValue(_NoTokens()),
      motorRepositoryProvider.overrideWithValue(_FakeRepo(overview ?? _schedules)),
    ],
    child: MaterialApp(theme: theme, home: screen),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home shows only components that need attention, in priority order, with their basis', (tester) async {
    await _pump(tester, const HomeScreen());
    expect(find.text('Halo, Pengendara'), findsOneWidget);
    expect(find.textContaining('/100', findRichText: true), findsNothing);
    expect(find.text('Ringkasan Komponen'), findsOneWidget);
    expect(find.text('Sistem rem'), findsOneWidget);
    expect(find.text('Perlu Diganti'), findsOneWidget);
    expect(find.text('Terlambat Servis'), findsOneWidget);
    expect(find.text('V-belt'), findsNothing);
    expect(tester.getTopLeft(find.text('Sistem rem')).dy, lessThan(tester.getTopLeft(find.text('Oli mesin')).dy));
    expect(find.text('kondisi'), findsOneWidget);
    expect(find.text('sisa interval'), findsOneWidget);
    expect(find.text('Lihat Semua Komponen'), findsOneWidget);
    expect(find.textContaining('Segera periksakan sistem rem'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('motor detail shows identity, category, cooling, summary and menus', (tester) async {
    await _pump(tester, const MotorcycleDetailScreen(id: 'm1'));
    expect(find.text('Matic'), findsOneWidget);
    expect(find.text('Pendingin cair'), findsOneWidget);
    expect(find.text('Ringkasan Perawatan'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bagikan riwayat servis'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Jadwal servis'), findsOneWidget);
    expect(find.text('Komponen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('motor kopling without data says the schedule cannot be computed', (tester) async {
    await _pump(tester, const ServiceScheduleScreen(id: 'm1'), overview: _notCovered);
    expect(find.text('Jadwal servis belum dapat dihitung'), findsOneWidget);
    expect(find.textContaining('motor kopling'), findsOneWidget);
  });

  testWidgets('schedule screen groups overdue, due, upcoming, needs-data and symptoms with their basis', (tester) async {
    await _pump(tester, const ServiceScheduleScreen(id: 'm1'));
    expect(find.text('Terlewat (1)'), findsOneWidget);
    expect(find.text('Jatuh tempo (1)'), findsOneWidget);
    expect(find.text('Berikutnya (1)'), findsOneWidget);
    expect(find.text('Perlu data servis terakhir (1)'), findsOneWidget);
    expect(find.textContaining('Tiap 2.000–4.000 km'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Sumber: Panduan Servis Motor Matic'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Cek saat ada gejala'), findsOneWidget);
    expect(find.text('Seal-seal'), findsOneWidget);
  });

  testWidgets('all components: attention first, then groups, numbers labelled condition or interval', (tester) async {
    await _pump(tester, const ComponentsScreen(id: 'm1'));
    expect(find.text('Perlu perhatian'), findsOneWidget);
    expect(find.text('CVT & transmisi'), findsOneWidget);
    expect(find.text('V-belt'), findsOneWidget);
    expect(find.text('Saat ada gejala'), findsOneWidget);
    expect(find.textContaining('kondisi', findRichText: true), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('component detail shows condition with its basis, AI inspection, recommendation and actions', (tester) async {
    await _pump(tester, const ComponentDetailScreen(motorcycleId: 'm1', componentId: 'c-brake'));
    expect(find.text('Detail Komponen'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.textContaining('skor gejala 58%'), findsOneWidget);
    expect(find.text('AI Inspeksi'), findsOneWidget);
    expect(find.textContaining('Dari jawaban Anda: Ya'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Lihat Riwayat'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Catat Servis'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('component detail offers replacement and shows the interval left without calling it condition', (tester) async {
    await _pump(tester, const ComponentDetailScreen(motorcycleId: 'm1', componentId: 'c-oil'));
    expect(find.text('Belum diperiksa'), findsOneWidget);
    expect(find.textContaining('Lewat 500 km'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Catat Penggantian'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Catat Penggantian'), findsOneWidget);
  });

  testWidgets('component history lists services and saved inspections', (tester) async {
    await _pump(tester, const ComponentHistoryScreen(motorcycleId: 'm1', componentId: 'c-oil'));
    expect(find.text('Ganti oli mesin'), findsOneWidget);
    expect(find.textContaining('Inspeksi AI'), findsOneWidget);
    expect(find.textContaining('Skor gejala 58%'), findsOneWidget);
  });

  testWidgets('record service lists tasks and preselects the one asked for', (tester) async {
    await _pump(tester, const RecordServiceScreen(motorcycleId: 'm1', componentId: 'c-oil', task: 'replace'));
    expect(find.text('Catat Servis'), findsOneWidget);
    expect(find.text('1 dipilih'), findsOneWidget);
    final box = tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'Ganti oli mesin'));
    expect(box.value, isTrue);
  });

  testWidgets('pull-to-refresh reloads screens without setState errors', (tester) async {
    for (final screen in const [HomeScreen(), MotorcycleDetailScreen(id: 'm1'), ServiceScheduleScreen(id: 'm1'), ComponentDetailScreen(motorcycleId: 'm1', componentId: 'c-oil')]) {
      await _pump(tester, screen);
      await tester.fling(find.byType(Scrollable).first, const Offset(0, 500), 1500);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('menu button opens a side drawer from the left', (tester) async {
    await _pump(tester, const HomeScreen());
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    expect(tester.getTopLeft(find.byType(Drawer)).dx, 0);
  });

  testWidgets('checklist, costs, and share screens render', (tester) async {
    await _pump(tester, const WeeklyChecklistScreen(id: 'm1'));
    expect(find.text('Ban'), findsOneWidget);
    await _pump(tester, const CostScreen(id: 'm1'));
    expect(find.textContaining('200.000'), findsWidgets);
    await _pump(tester, const ShareHistoryScreen(id: 'm1'));
    expect(find.text('Unduh PDF riwayat servis'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('dark mode', () {
    final screens = <String, Widget>{
      'Beranda': const HomeScreen(),
      'Detail motor': const MotorcycleDetailScreen(id: 'm1'),
      'Jadwal servis': const ServiceScheduleScreen(id: 'm1'),
      'Semua komponen': const ComponentsScreen(id: 'm1'),
      'Detail komponen': const ComponentDetailScreen(motorcycleId: 'm1', componentId: 'c-brake'),
    };
    for (final entry in screens.entries) {
      testWidgets('${entry.key} uses the dark colours', (tester) async {
        await _pump(tester, entry.value, theme: darkAppTheme);
        expect(tester.takeException(), isNull);
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        final background = scaffold.backgroundColor ?? darkAppTheme.scaffoldBackgroundColor;
        expect(background.computeLuminance(), lessThan(0.05));
        // No white panel left on a dark screen.
        final whites = tester.widgetList<Material>(find.byType(Material)).where((m) => m.color == Colors.white);
        expect(whites, isEmpty);
      });
    }
  });
}
