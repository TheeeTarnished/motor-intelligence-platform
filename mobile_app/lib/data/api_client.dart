import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'token_store.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

String defaultApiBaseUrl({bool isWeb = false, bool isWindows = false}) {
  const configured = String.fromEnvironment('API_BASE_URL');
  if (configured.isNotEmpty) return configured;
  if (isWeb) return 'http://localhost:3001/api/v1';
  if (isWindows) return 'http://localhost:3001/api/v1';
  return 'http://10.0.2.2:3001/api/v1';
}

class ApiClient {
  ApiClient({required TokenStore tokenStore, String? baseUrl, Dio? dio})
    : _tokenStore = tokenStore,
      dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: _normalizeBaseUrl(
                baseUrl ??
                    defaultApiBaseUrl(
                      isWeb: kIsWeb,
                      isWindows: !kIsWeb && defaultTargetPlatform == TargetPlatform.windows,
                    ),
              ),
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: const {'Accept': 'application/json'},
            ),
          ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.extra['skipAuth'] != true) {
            final token = await _tokenStore.readAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          final canRefresh =
              error.response?.statusCode == 401 &&
              request.extra['skipAuth'] != true &&
              request.extra['retried'] != true &&
              // Sign-in endpoints answer 401 for a wrong password or code;
              // that is never an expired session.
              !request.path.contains('/auth/');
          if (!canRefresh) {
            handler.next(error);
            return;
          }
          try {
            final token = await _refreshAccessToken();
            if (token == null) {
              await _tokenStore.clear();
              handler.next(error);
              return;
            }
            final response = await this.dio.fetch<dynamic>(
              request
                ..extra['retried'] = true
                ..headers['Authorization'] = 'Bearer $token',
            );
            handler.resolve(response);
          } catch (_) {
            await _tokenStore.clear();
            handler.next(error);
          }
        },
      ),
    );
  }

  final Dio dio;
  final TokenStore _tokenStore;
  Future<String?>? _refreshing;

  static String _normalizeBaseUrl(String value) =>
      value.endsWith('/') ? value.substring(0, value.length - 1) : value;

  Future<String?> _refreshAccessToken() {
    final ongoing = _refreshing;
    if (ongoing != null) return ongoing;
    final future = _performRefresh();
    _refreshing = future;
    return future.whenComplete(() => _refreshing = null);
  }

  Future<String?> _performRefresh() async {
    final refreshToken = await _tokenStore.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final response = await dio.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
        options: Options(extra: {'skipAuth': true}),
      );
      final data = _data(response.data);
      final access = _token(data, ['accessToken', 'access_token']);
      final refresh =
          _token(data, ['refreshToken', 'refresh_token']) ?? refreshToken;
      if (access == null) return null;
      await _tokenStore.saveTokens(accessToken: access, refreshToken: refresh);
      return access;
    } on DioException {
      return null;
    }
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async =>
      _unwrap(await dio.get<dynamic>(path, queryParameters: queryParameters));

  Future<dynamic> post(String path, {Object? data}) async =>
      _unwrap(await dio.post<dynamic>(path, data: data));

  Future<dynamic> patch(String path, {Object? data}) async =>
      _unwrap(await dio.patch<dynamic>(path, data: data));

  Future<dynamic> delete(String path, {Object? data}) async =>
      _unwrap(await dio.delete<dynamic>(path, data: data));

  dynamic _unwrap(Response<dynamic> response) {
    final body = response.data;
    if (body is Map &&
        body.containsKey('success') &&
        body['success'] == false) {
      final raw = body['message'] ?? body['error'];
      final detail =
          raw is Map
              ? raw['message']?.toString()
              : raw?.toString();
      throw ApiException(
        detail ?? 'Permintaan tidak berhasil.',
        statusCode: response.statusCode,
      );
    }
    if (body is Map && body.containsKey('data')) return body['data'];
    return body;
  }

  Map<String, dynamic> _data(dynamic value) {
    if (value is Map) {
      final body = value.map((key, value) => MapEntry(key.toString(), value));
      final data = body['data'];
      return data is Map
          ? data.map((key, value) => MapEntry(key.toString(), value))
          : body;
    }
    return <String, dynamic>{};
  }

  String? _token(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().isNotEmpty) return value.toString();
    }
    return null;
  }

  static ApiException toApiException(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final response = error.response;
      final body = response?.data;
      String? message;
      if (body is Map) {
        final raw = body['message'] ?? body['error'];
        if (raw is Map) {
          final nested = raw['message'] ?? raw['error'];
          if (nested is List) {
            message = nested.map((item) => item.toString()).join('\n');
          } else if (nested != null) {
            message = nested.toString();
          }
        } else if (raw is List) {
          message = raw.map((item) => item.toString()).join('\n');
        } else if (raw != null) {
          message = raw.toString();
        }
      }
      message ??= switch (error.type) {
        DioExceptionType.connectionTimeout || DioExceptionType.receiveTimeout =>
          'Waktu koneksi habis. Periksa jaringan lalu coba lagi.',
        DioExceptionType.connectionError =>
          'Tidak dapat terhubung ke server. Jalankan backend dahulu. Windows: docker compose --env-file .env.mip.local up -d postgres api',
        _ => 'Permintaan gagal. Silakan coba lagi.',
      };
      return ApiException(message, statusCode: response?.statusCode);
    }
    return ApiException('Terjadi kesalahan. Silakan coba lagi.');
  }
}
