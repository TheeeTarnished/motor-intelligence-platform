import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motor_intelligence_mobile/data/api_client.dart';
import 'package:motor_intelligence_mobile/data/auth_repository.dart';
import 'package:motor_intelligence_mobile/data/models.dart';
import 'package:motor_intelligence_mobile/data/token_store.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
import 'package:motor_intelligence_mobile/trip/trip_controller.dart';
import 'package:motor_intelligence_mobile/trip/trip_storage.dart';
import 'package:motor_intelligence_mobile/ui/app_theme.dart';
import 'package:motor_intelligence_mobile/ui/delete_account.dart';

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

/// Signed in as user-1; only the password "benar123" deletes the account.
class _FakeAuth extends AuthRepository {
  _FakeAuth() : super(ApiClient(tokenStore: _NoTokens()), _NoTokens());
  final deleted = <String>[];

  @override
  Future<UserProfile?> restoreSession() async => const UserProfile(id: 'user-1', email: 'rider@example.com');

  @override
  Future<void> deleteAccount(String password) async {
    if (password != 'benar123') throw const ApiException('Kata sandi salah', statusCode: 403);
    deleted.add(password);
  }
}

void main() {
  testWidgets('Hapus Akun asks for the password, then deletes the account and local trips', (tester) async {
    final auth = _FakeAuth();
    final trips = MemoryTripStorage();
    await trips.write('settings', {'home': null});
    var leftProfile = false;
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      tripStorageFactoryProvider.overrideWithValue((_) => trips),
    ]);
    addTearDown(container.dispose);
    await container.read(authProvider.future);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: lightAppTheme,
        home: Scaffold(body: DeleteAccountButton(onDeleted: () => leftProfile = true)),
      ),
    ));
    await tester.tap(find.text('Hapus Akun'));
    await tester.pumpAndSettle();

    // Nothing is sent until the box is ticked.
    await tester.enterText(find.byType(TextField), 'benar123');
    await tester.tap(find.text('Hapus Permanen'));
    await tester.pumpAndSettle();
    expect(find.text('Centang pernyataan bahwa data akan hilang permanen.'), findsOneWidget);
    expect(auth.deleted, isEmpty);

    // A wrong password shows the API message and keeps the user signed in.
    await tester.tap(find.byType(Checkbox));
    await tester.enterText(find.byType(TextField), 'salah');
    await tester.tap(find.text('Hapus Permanen'));
    await tester.pumpAndSettle();
    expect(find.text('Kata sandi salah'), findsOneWidget);
    expect(container.read(authProvider).value?.id, 'user-1');

    await tester.enterText(find.byType(TextField), 'benar123');
    await tester.tap(find.text('Hapus Permanen'));
    await tester.pumpAndSettle();
    expect(auth.deleted, ['benar123']);
    expect(container.read(authProvider).value, isNull);
    expect(await trips.keys(), isEmpty);
    expect(leftProfile, isTrue);
    expect(find.text('Akun dan semua datanya sudah dihapus.'), findsOneWidget);
  });
}
