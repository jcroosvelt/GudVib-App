import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// The server could not be reached (network down, timeout, DNS, TLS).
class ApiUnreachable implements Exception {}

/// The server answered with an error or an unreadable body.
class ApiFailure implements Exception {
  ApiFailure(this.statusCode, [this.code]);

  final int statusCode;

  /// The server's short reason, such as `pin_wrong`.
  final String? code;
}

class ApiClient {
  ApiClient(
    this._http,
    this.baseUrl, {
    this.timeout = const Duration(seconds: 10),
  });

  final http.Client _http;
  final Uri baseUrl;
  final Duration timeout;

  Future<Map<String, Object?>> getJson(
    String path, {
    Map<String, String>? query,
    String? token,
    Duration? timeout,
  }) => _send('GET', path, query: query, token: token, timeout: timeout);

  Future<Map<String, Object?>> postJson(
    String path, {
    Map<String, Object?>? body,
    String? token,
    Duration? timeout,
  }) => _send('POST', path, body: body, token: token, timeout: timeout);

  Future<Map<String, Object?>> patchJson(
    String path, {
    Map<String, Object?>? body,
    String? token,
  }) => _send('PATCH', path, body: body, token: token);

  Future<Map<String, Object?>> putJson(
    String path, {
    Map<String, Object?>? body,
    String? token,
  }) => _send('PUT', path, body: body, token: token);

  Future<Map<String, Object?>> deleteJson(String path, {String? token}) =>
      _send('DELETE', path, token: token);

  static String? _code(String body) {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded case {'error': {'code': final String code}}) return code;
    } on FormatException {
      // No readable reason.
    }
    return null;
  }

  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? token,
    Duration? timeout,
  }) async {
    final limit = timeout ?? this.timeout;
    final prefix = baseUrl.path.replaceFirst(RegExp(r'/$'), '');
    final request = http.Request(
      method,
      baseUrl.replace(path: '$prefix/v1/$path', queryParameters: query),
    );
    request.headers['accept'] = 'application/json';
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(limit),
      ).timeout(limit);
    } on TimeoutException {
      throw ApiUnreachable();
    } on http.ClientException {
      throw ApiUnreachable();
    }
    if (response.statusCode == 204) return const {};
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiFailure(response.statusCode, _code(response.body));
    }
    try {
      final Object? decoded = jsonDecode(response.body);
      if (decoded is Map<String, Object?>) {
        return decoded;
      }
    } on FormatException {
      // Falls through: an unreadable body is a server failure.
    }
    throw ApiFailure(response.statusCode);
  }
}

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final apiClientProvider = Provider<ApiClient?>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);
  return baseUrl == null
      ? null
      : ApiClient(ref.watch(httpClientProvider), baseUrl);
});
