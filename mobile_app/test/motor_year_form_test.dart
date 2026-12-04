import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:motor_intelligence_mobile/data/api_client.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/motor_repository.dart';
import 'package:motor_intelligence_mobile/data/token_store.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
import 'package:motor_intelligence_mobile/ui/app_screens.dart';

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

class _Repo extends MotorRepository {
  _Repo(this.motor) : super(ApiClient(tokenStore: _NoTokens()));
  final Motorcycle motor;
  Map<String, dynamic>? saved;
  @override
  Future<Motorcycle> motorcycle(String id) async => motor;
  @override
  Future<Motorcycle> updateMotorcycle(String id, Map<String, dynamic> values) async {
    saved = values;
    return motor;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('a saved year before the model was sold is flagged and cannot be saved', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _Repo(const Motorcycle(id: 'm1', brand: 'Honda', model: 'Stylo 160', category: 'matic', productionYear: 2020, odometerKm: 100));
    await tester.pumpWidget(ProviderScope(
      overrides: [motorRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: MotorcycleFormScreen(id: 'm1')),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tahun 2020 tidak sesuai'), findsOneWidget);
    expect(find.text('Honda Stylo 160 dijual sejak 2024.'), findsNothing, reason: 'error replaces helper');
    await tester.tap(find.text('Simpan motor'));
    await tester.pumpAndSettle();
    expect(repo.saved, isNull);

    await tester.tap(find.byKey(const ValueKey('year-Honda-Stylo 160')));
    await tester.pumpAndSettle();
    expect(find.text('2023'), findsNothing);
    await tester.tap(find.text('2024').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan motor'));
    await tester.pumpAndSettle();
    expect(repo.saved?['productionYear'], 2024);
  });
}
