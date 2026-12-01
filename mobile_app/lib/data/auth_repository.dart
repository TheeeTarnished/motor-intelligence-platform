import 'package:dio/dio.dart';

import 'api_client.dart';
import 'models.dart';
import 'token_store.dart';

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

  Future<UserProfile> login(String email, String password) async {
    final response = await _api.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    await _saveTokens(response);
    return UserProfile.fromJson(_object(await _api.get('/users/me')));
  }

  Future<UserProfile> register(
    String email,
    String password,
    String name,
  ) async {
    final response = await _api.post(
      '/auth/register',
      data: {'email': email, 'password': password, 'name': name},
    );
    final hasTokens = await _saveTokens(response);
    if (!hasTokens) return login(email, password);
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

  static String? _string(dynamic value) =>
      value == null ? null : value.toString();
}
