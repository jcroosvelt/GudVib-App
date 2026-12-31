import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'net_client.dart';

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
    // A weak mobile network takes a long while: giving up too soon would
    // call it no network at all.
    this.timeout = const Duration(seconds: 30),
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

  /// A link to a stored file, as the server gave it: whole, or relative to it.
  Uri _link(String link) {
    final prefix = baseUrl.path.replaceFirst(RegExp(r'/$'), '');
    return baseUrl.replace(path: '$prefix/v1/').resolve(link);
  }

  /// Sends an encrypted file to its link. No session travels with it.
  Future<void> putBytes(String link, Uint8List bytes) async {
    final request = http.Request('PUT', _link(link))
      ..headers['content-type'] = 'application/octet-stream'
      ..bodyBytes = bytes;
    await _file(request);
  }

  /// Sends a large file to its link as it is read, saying how far it is.
  Future<void> putStream(
    String link,
    Stream<List<int>> bytes,
    int length,
    void Function(double done) progress,
  ) async {
    var sent = 0;
    final request =
        _Stream(
            'PUT',
            _link(link),
            bytes.map((chunk) {
              sent += chunk.length;
              progress(sent / length);
              return chunk;
            }),
          )
          ..contentLength = length
          ..headers['content-type'] = 'application/octet-stream';
    await _file(request);
  }

  Future<Uint8List> getBytes(String link) async =>
      (await _file(http.Request('GET', _link(link)))).bodyBytes;

  /// The bytes [start] to [end] - 1 of a stored file.
  Future<Uint8List> getRange(String link, int start, int end) async {
    final response = await _file(
      http.Request('GET', _link(link))
        ..headers['range'] = 'bytes=$start-${end - 1}',
    );
    // A store that ignores the range answers with the whole file.
    return response.statusCode == 206
        ? response.bodyBytes
        : Uint8List.sublistView(response.bodyBytes, start, end);
  }

  Future<http.Response> _file(http.BaseRequest request) async {
    // A large video on a slow network takes minutes.
    const limit = Duration(minutes: 15);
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
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiFailure(response.statusCode);
    }
    return response;
  }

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
    final url = baseUrl.replace(
      path: '$prefix/v1/$path',
      queryParameters: query,
    );
    http.Request request() {
      final request = http.Request(method, url);
      request.headers['accept'] = 'application/json';
      if (token != null) request.headers['authorization'] = 'Bearer $token';
      if (body != null) {
        request.headers['content-type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      return request;
    }

    Future<http.Response> ask() async =>
        http.Response.fromStream(await _http.send(request()).timeout(limit))
            .timeout(limit);

    http.Response response;
    try {
      try {
        response = await ask();
      } on http.ClientException {
        // A mobile network often drops a connection that was kept open:
        // reading is asked a second time, on a new one.
        if (method != 'GET') rethrow;
        response = await ask();
      }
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

class _Stream extends http.BaseRequest {
  _Stream(super.method, super.url, this._bytes);

  final Stream<List<int>> _bytes;

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(_bytes);
  }
}

final httpClientProvider = Provider<http.Client>((ref) {
  final client = MeteredClient();
  ref.onDispose(client.close);
  return client;
});

final apiClientProvider = Provider<ApiClient?>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);
  return baseUrl == null
      ? null
      : ApiClient(ref.watch(httpClientProvider), baseUrl);
});
