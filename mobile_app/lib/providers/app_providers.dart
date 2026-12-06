import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api_client.dart';
import '../data/auth_repository.dart';
import '../data/models.dart';
import '../data/motor_repository.dart';
import '../data/token_store.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());
final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(tokenStore: ref.watch(tokenStoreProvider)),
);
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStoreProvider),
  ),
);
final motorRepositoryProvider = Provider<MotorRepository>(
  (ref) => MotorRepository(ref.watch(apiClientProvider)),
);

final authProvider = AsyncNotifierProvider<AuthController, UserProfile?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<UserProfile?> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  Future<UserProfile?> build() => _repository.restoreSession();

  /// Password step of sign-in; the session starts in [verifyCode].
  Future<CodeChallenge> login(String email, String password) =>
      _repository.login(email, password);

  Future<CodeChallenge> register(String email, String password, String name) =>
      _repository.register(email, password, name);

  Future<CodeChallenge> resendCode(String challengeId) =>
      _repository.resendCode(challengeId);

  Future<void> verifyCode(String challengeId, String code) =>
      _run(() => _repository.verifyCode(challengeId, code));

  Future<void> demo() => _run(_repository.demo);

  Future<void> updateProfile({required String name, String? phone}) =>
      _run(() => _repository.updateProfile(name: name, phone: phone));

  Future<void> logout() async {
    state = const AsyncLoading();
    await _repository.logout();
    state = const AsyncData(null);
  }

  Future<void> _run(Future<UserProfile> Function() action) async {
    final previous = state.whenOrNull(data: (user) => user);
    state = const AsyncLoading();
    try {
      state = AsyncData(await action());
    } catch (error) {
      state = AsyncData(previous);
      rethrow;
    }
  }
}

/// Signed-in user's profile photo; refetched when the signed-in user changes.
final avatarProvider = FutureProvider<Uint8List?>((ref) async {
  final user = ref.watch(authProvider).whenOrNull(data: (user) => user);
  if (user == null) return null;
  return ref.read(motorRepositoryProvider).avatarBytes();
});

final motorcyclesProvider = FutureProvider<List<Motorcycle>>(
  (ref) => ref.watch(motorRepositoryProvider).motorcycles(),
);
