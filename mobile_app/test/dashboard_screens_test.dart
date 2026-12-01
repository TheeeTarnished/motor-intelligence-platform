import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:motor_intelligence_mobile/data/api_client.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/motor_repository.dart';
import 'package:motor_intelligence_mobile/data/token_store.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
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

const _motor = Motorcycle(id: 'm1', brand: 'Honda', model: 'PCX 160', productionYear: 2023, odometerKm: 18350, usageProfile: 'flood');

final _schedules = ScheduleOverview.fromJson({
  'reliable': true,
  'usageProfile': 'flood',
  'schedules': [
    {
      'id': 's1', 'ruleId': 'r1', 'dueStatus': 'overdue', 'dueOdometer': 16000, 'conditionPercent': 0, 'remainingKm': -2350,
      'usageCondition': 'flood', 'usageProfileApplied': true,
      'source': {'reference': 'Buku Pedoman Pemilik PCX 160', 'version': '2023', 'note': 'Tabel perawatan berkala'},
      'rule': {'id': 'r1', 'componentId': 'c1', 'component': {'id': 'c1', 'code': 'engine-oil', 'name': 'Oli mesin'}},
      'lastRecord': {'performedAt': '2026-06-01T00:00:00.000Z', 'odometerValue': 12000},
    },
    {
      'id': 's2', 'ruleId': 'r2', 'dueStatus': 'unknown',
      'source': {'reference': 'Buku Pedoman Pemilik PCX 160', 'version': '2023'},
      'rule': {'id': 'r2', 'componentId': 'c2', 'component': {'id': 'c2', 'code': 'brakes', 'name': 'Sistem rem'}},
    },
  ],
});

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

Future<void> _pump(WidgetTester tester, Widget screen, {ScheduleOverview? overview}) async {
  await initializeDateFormatting('id_ID');
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      tokenStoreProvider.overrideWithValue(_NoTokens()),
      motorRepositoryProvider.overrideWithValue(_FakeRepo(overview ?? _schedules)),
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home shows score, component summary, and recommendation from real data', (tester) async {
    await _pump(tester, const HomeScreen());
    expect(find.text('Halo, Pengendara'), findsOneWidget);
    expect(find.text('Kondisi Motor'), findsOneWidget);
    // Average of known components: oil 0% (overdue schedule) and brakes 62% (diagnosis) -> 31.
    expect(find.textContaining('31/100', findRichText: true), findsOneWidget);
    expect(find.text('PERLU PERHATIAN'), findsOneWidget);
    expect(find.text('Ringkasan Komponen'), findsOneWidget);
    expect(find.text('Perlu Diganti'), findsOneWidget);
    expect(find.text('Perlu Diperiksa'), findsOneWidget);
    expect(find.text('Belum dinilai'), findsOneWidget);
    expect(find.text('Rantai dan gear'), findsNothing); // belt/unknown drive: no chain
    expect(find.textContaining('Ganti/periksa oli mesin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('motor detail shows component grid with statuses and feature menu', (tester) async {
    await _pump(tester, const MotorcycleDetailScreen(id: 'm1'));
    expect(find.text('Komponen Motor'), findsOneWidget);
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('Perlu Diperiksa'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bagikan riwayat servis'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Checklist mingguan'), findsOneWidget);
    expect(find.text('Biaya perawatan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pull-to-refresh reloads screens without setState errors', (tester) async {
    for (final screen in const [HomeScreen(), MotorcycleDetailScreen(id: 'm1'), ComponentDetailScreen(motorcycleId: 'm1', componentId: 'c2')]) {
      await _pump(tester, screen);
      await tester.fling(find.byType(Scrollable).first, const Offset(0, 500), 1500);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('without sourced rules or diagnoses components show "Belum dinilai"', (tester) async {
    await _pump(tester, const MotorcycleDetailScreen(id: 'm1'),
        overview: ScheduleOverview.fromJson({'reliable': false, 'message': 'Belum ada data bersumber untuk motor ini.', 'schedules': []}));
    expect(find.text('Belum dinilai'), findsNWidgets(2));
    expect(find.textContaining('Belum ada data jadwal bersumber'), findsOneWidget);
  });

  testWidgets('component detail shows AI inspection result and actions', (tester) async {
    await _pump(tester, const ComponentDetailScreen(motorcycleId: 'm1', componentId: 'c2'));
    expect(find.text('Detail Komponen'), findsOneWidget);
    expect(find.text('Sistem rem'), findsOneWidget);
    expect(find.text('AI Inspeksi'), findsOneWidget);
    expect(find.text('Hasil Analisis AI'), findsOneWidget);
    expect(find.text('Ketebalan kampas rem menipis'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Lihat Riwayat'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Catat Penggantian'), findsOneWidget);
    expect(find.text('Lihat Riwayat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('component detail shows sourced schedule with severe-use note', (tester) async {
    await _pump(tester, const ComponentDetailScreen(motorcycleId: 'm1', componentId: 'c1'));
    expect(find.text('Buku Pedoman Pemilik PCX 160 (2023)'), findsOneWidget);
    expect(find.text('lewat 2.350 km'), findsOneWidget);
    expect(find.textContaining('Sering melewati banjir'), findsOneWidget);
    expect(find.text('Periksa sekarang'), findsOneWidget);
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
}
