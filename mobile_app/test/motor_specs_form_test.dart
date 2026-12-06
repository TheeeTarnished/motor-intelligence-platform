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

/// Mirrors the API's table for Honda Beat: carburetor until 2011, open in 2012, injection from 2013.
class _Repo extends MotorRepository {
  _Repo(this.motor) : super(ApiClient(tokenStore: _NoTokens()));
  final Motorcycle motor;
  Map<String, dynamic>? saved;
  @override
  Future<Motorcycle> motorcycle(String id) async => motor;
  @override
  Future<ModelSpecs> modelSpecs(String brand, String model, int? year) async => ModelSpecs(
        covered: true,
        facts: {
          'fuelSystem': year == null || year == 2012 ? null : (year < 2012 ? 'carburetor' : 'fi'),
          'frontBrakeType': 'disc',
          'rearBrakeType': 'drum',
        },
        notes: {if (year == 2012) 'fuelSystem': 'BeAT injeksi dirilis Oktober 2012.'},
      );
  @override
  Future<Motorcycle> updateMotorcycle(String id, Map<String, dynamic> values) async {
    saved = values;
    return motor;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('facts fixed for the model and year are shown locked and saved; a change-over year is left to the user', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _Repo(const Motorcycle(
      id: 'm1', brand: 'Honda', model: 'Beat', category: 'matic', productionYear: 2010, odometerKm: 100,
      fuelSystem: 'fi', frontBrakeType: 'drum', rearBrakeType: 'disc',
    ));
    await tester.pumpWidget(ProviderScope(
      overrides: [motorRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: MotorcycleFormScreen(id: 'm1')),
    ));
    await tester.pumpAndSettle();

    for (final fact in ModelSpecs.factKeys) {
      expect(find.byKey(ValueKey('fixed-$fact')), findsOneWidget, reason: '$fact is locked');
    }
    expect(find.text('Karburator'), findsOneWidget);
    expect(find.text('Cakram'), findsOneWidget);
    expect(find.text('Tromol'), findsOneWidget);

    await tester.tap(find.text('Simpan motor'));
    await tester.pumpAndSettle();
    expect(repo.saved?['fuelSystem'], 'carburetor');
    expect(repo.saved?['frontBrakeType'], 'disc');
    expect(repo.saved?['rearBrakeType'], 'drum');

    await tester.tap(find.byKey(const ValueKey('year-Honda-Beat')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2012').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fixed-fuelSystem')), findsNothing);
    expect(find.text('BeAT injeksi dirilis Oktober 2012.'), findsOneWidget);
    expect(find.text('Belum tahu'), findsOneWidget, reason: 'the old locked value is not kept');
    expect(find.byKey(const ValueKey('fixed-rearBrakeType')), findsOneWidget);
  });
}
