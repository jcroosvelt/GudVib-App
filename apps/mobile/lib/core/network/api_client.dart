import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// The server could not be reached (network down, timeout, DNS, TLS).
class ApiUnreachable implements Exception {}

/// The server answered with an error or an unreadable body.
class ApiFailure implements Exception {
  ApiFailure(this.statusCode);

  final int statusCode;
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
    String path, [
    Map<String, String>? query,
  ]) async {
    final prefix = baseUrl.path.replaceFirst(RegExp(r'/$'), '');
    final uri = baseUrl.replace(
      path: '$prefix/v1/$path',
      queryParameters: query,
    );
    final http.Response response;
    try {
      response = await _http
          .get(uri, headers: {'accept': 'application/json'})
          .timeout(timeout);
    } on TimeoutException {
      throw ApiUnreachable();
    } on http.ClientException {
      throw ApiUnreachable();
    }
    if (response.statusCode != 200) throw ApiFailure(response.statusCode);
    try {
      final Object? body = jsonDecode(response.body);
      if (body is Map<String, Object?>) {
        return body;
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
