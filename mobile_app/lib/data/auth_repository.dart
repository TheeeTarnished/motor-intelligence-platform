import 'package:dio/dio.dart';

import 'api_client.dart';
import 'models.dart';
import 'token_store.dart';

/// A sign-in waiting for the 6-digit code that the API emailed.
class CodeChallenge {
  const CodeChallenge({
    required this.challengeId,
    required this.email,
    required this.expiresInSeconds,
  });

  factory CodeChallenge.fromJson(Map<String, dynamic> json) => CodeChallenge(
    challengeId: json['challengeId']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    expiresInSeconds: (json['expiresIn'] as num?)?.toInt() ?? 600,
  );

  final String challengeId;
  final String email;
  final int expiresInSeconds;
}

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  Future<UserProfile?> restoreSession() async {
    String? access;
    String? refresh;
    try {
      access = await _tokens.readAccessToken();
      refresh = await _tokens.readRefreshToken();
    } catch (_) {
      // Unavailable/corrupt secure storage means no usable session; never let
      // a storage failure crash startup or leave the app stuck loading.
      try {
        await _tokens.clear();
      } catch (_) {}
      return null;
    }
    if ((access == null || access.isEmpty) &&
        (refresh == null || refresh.isEmpty))
      return null;
    try {
      return UserProfile.fromJson(_object(await _api.get('/users/me')));
    } catch (_) {
      await _tokens.clear();
      return null;
    }
  }

  /// Checks the password; the API then emails a 6-digit code. No tokens yet.
  Future<CodeChallenge> login(String email, String password) async =>
      CodeChallenge.fromJson(
        _map(
          await _api.post(
            '/auth/login',
            data: {'email': email, 'password': password},
          ),
        ),
      );

  /// Creates the account; like [login] it only returns a code challenge.
  Future<CodeChallenge> register(
    String email,
    String password,
    String name,
  ) async => CodeChallenge.fromJson(
    _map(
      await _api.post(
        '/auth/register',
        data: {'email': email, 'password': password, 'name': name},
      ),
    ),
  );

  Future<CodeChallenge> resendCode(String challengeId) async =>
      CodeChallenge.fromJson(
        _map(
          await _api.post(
            '/auth/resend-code',
            data: {'challengeId': challengeId},
          ),
        ),
      );

  /// Exchanges the emailed code for a session.
  Future<UserProfile> verifyCode(String challengeId, String code) async {
    final response = await _api.post(
      '/auth/verify-code',
      data: {'challengeId': challengeId, 'code': code},
    );
    return _signedIn(response);
  }

  /// Shared demo account; the API allows it without a code outside production.
  Future<UserProfile> demo() async => _signedIn(await _api.post('/auth/demo'));

  /// Always answers with the same neutral message, registered email or not.
  Future<String> forgotPassword(String email) async =>
      _map(
        await _api.post('/auth/forgot-password', data: {'email': email}),
      )['message']?.toString() ??
      'Jika email terdaftar, kode sudah dikirim.';

  Future<String> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async =>
      _map(
        await _api.post(
          '/auth/reset-password',
          data: {'email': email, 'code': code, 'password': password},
        ),
      )['message']?.toString() ??
      'Kata sandi sudah diganti.';

  Future<UserProfile> _signedIn(dynamic response) async {
    if (!await _saveTokens(response)) {
      throw const ApiException('Respons masuk dari server tidak lengkap.');
    }
    return UserProfile.fromJson(_object(await _api.get('/users/me')));
  }

  Future<UserProfile> updateProfile({
    required String name,
    String? phone,
  }) async => UserProfile.fromJson(
    _object(
      await _api.patch(
        '/users/me',
        data: {'name': name, if (phone != null) 'phone': phone},
      ),
    ),
  );

  /// Permanently deletes the account on the server (password asked again),
  /// then forgets the session on this device.
  Future<void> deleteAccount(String password) async {
    await _api.delete('/users/me', data: {'password': password});
    await _tokens.clear();
  }

  Future<void> logout() async {
    final refresh = await _tokens.readRefreshToken();
    try {
      await _api.post(
        '/auth/logout',
        data: {if (refresh != null) 'refreshToken': refresh},
      );
    } on DioException {
      // Local credentials are always removed even when the API is unreachable.
    } finally {
      await _tokens.clear();
    }
  }

  Future<bool> _saveTokens(dynamic response) async {
    // Read tokens from the raw session payload ({user, accessToken,
    // refreshToken, ...}); _object() unwraps to the user profile and would
    // drop the tokens.
    final body =
        response is Map
            ? response.map((key, value) => MapEntry(key.toString(), value))
            : <String, dynamic>{};
    final nested =
        body['tokens'] is Map
            ? (body['tokens'] as Map).map(
              (key, value) => MapEntry(key.toString(), value),
            )
            : body;
    final access = _string(nested['accessToken'] ?? nested['access_token']);
    final refresh = _string(nested['refreshToken'] ?? nested['refresh_token']);
    if (access == null || refresh == null) return false;
    await _tokens.saveTokens(accessToken: access, refreshToken: refresh);
    return true;
  }

  static Map<String, dynamic> _object(dynamic value) {
    if (value is Map) {
      final map = value.map((key, value) => MapEntry(key.toString(), value));
      final nested = map['user'] ?? map['profile'];
      return nested is Map
          ? nested.map((key, value) => MapEntry(key.toString(), value))
          : map;
    }
    return <String, dynamic>{};
  }

  static Map<String, dynamic> _map(dynamic value) => value is Map
      ? value.map((key, value) => MapEntry(key.toString(), value))
      : <String, dynamic>{};

  static String? _string(dynamic value) =>
      value == null ? null : value.toString();
}
