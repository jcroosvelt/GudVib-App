import 'package:http/http.dart' as http;

import 'net_client_web.dart' if (dart.library.io) 'net_client_io.dart';

/// The proxy to go through, `host:port`; empty for none. Read at each
/// connection, so that a change needs no restart.
var proxyAddress = '';

/// Bytes of GudVib's own requests since the last time they were kept. Calls
/// and pages opened in the browser are not counted.
var bytesSent = 0;
var bytesReceived = 0;

/// Every request of the app goes through here.
class MeteredClient extends http.BaseClient {
  MeteredClient([http.Client? inner]) : _inner = inner ?? platformClient();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final length = request.contentLength ?? 0;
    final response = await _inner.send(request);
    bytesSent += length;
    return http.StreamedResponse(
      response.stream.map((chunk) {
        bytesReceived += chunk.length;
        return chunk;
      }),
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
