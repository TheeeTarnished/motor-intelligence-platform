import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:motor_intelligence_mobile/data/api_client.dart';
import 'package:motor_intelligence_mobile/data/motor_repository.dart';
import 'package:motor_intelligence_mobile/data/token_store.dart';
import 'package:motor_intelligence_mobile/providers/app_providers.dart';
import 'package:motor_intelligence_mobile/ui/diagnostic_screens.dart';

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
  _Repo() : super(ApiClient(tokenStore: _NoTokens()));
  @override
  Future<List<Map<String, dynamic>>> diagnosticHistory() async => const [];
}

void main() {
  testWidgets('diagnosis history opened as the only page offers a way back to Beranda', (tester) async {
    final router = GoRouter(initialLocation: '/diagnostics/history', routes: [
      GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('Beranda'))),
      GoRoute(path: '/diagnostics/history', builder: (_, _) => const DiagnosticHistoryScreen()),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [motorRepositoryProvider.overrideWithValue(_Repo())],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali ke Beranda'));
    await tester.pumpAndSettle();
    expect(find.text('Beranda'), findsOneWidget);
  });
}
