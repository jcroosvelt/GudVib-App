import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/auth/data/auth_repository.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/media/data/sealed_upload.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fakes.dart';

const _part = 5 * 1024 * 1024;

/// A server that keeps the parts it receives.
class _Server {
  final arrived = <int, int>{};
  final asked = <String>[];
  var cut = <int>{};
  var created = 0;
  var forgotten = false;

  late final session = RemoteAuthRepository(
    api: ApiClient(MockClient(answer), Uri.parse('https://api.example.test')),
    google: FakeGoogle(),
    store: MemoryStore(),
    platform: 'android',
  );

  Future<http.Response> answer(http.Request request) async {
    final path = request.url.path.replaceFirst('/v1/', '');
    asked.add('${request.method} $path');
    http.Response json(Object body) => http.Response(jsonEncode(body), 200);
    if (request.method == 'PUT') {
      final number = int.parse(path.split('/').last);
      if (cut.contains(number)) throw http.ClientException('cut');
      arrived[number] = request.bodyBytes.length;
      return http.Response('', 200);
    }
    if (path == 'media') {
      created++;
      return json({'id': 'm$created', 'url': '', 'partSize': _part});
    }
    if (path.endsWith('/parts')) {
      if (forgotten) return http.Response('', 404);
      return json({
        'done': [...arrived.keys],
        'partSize': _part,
        'complete': false,
      });
    }
    if (path.contains('/parts/')) {
      return json({'url': 'put/${path.split('/').last}'});
    }
    return http.Response('', 204);
  }
}

void main() {
  final sealed = Uint8List(_part * 2 + 100);

  Future<String> send(_Server server, MemoryBlobs blobs) => sendSealed(
    server.session,
    sealed,
    purpose: 'message',
    chatIds: const ['c1'],
    resume: (blobs: blobs, owner: 'me'),
    waits: const [Duration.zero],
  );

  test('a cut upload takes up where it stopped', () async {
    final server = _Server()..cut = {3};
    final blobs = MemoryBlobs();
    await expectLater(send(server, blobs), throwsA(isA<AuthFailure>()));
    expect(server.arrived.keys, [1, 2]);

    server
      ..cut = {}
      ..asked.clear();
    expect(await send(server, blobs), 'm1');
    expect(server.created, 1);
    // Only the part that was missing left again.
    expect(server.asked.where((a) => a.startsWith('PUT')), ['PUT put/3']);
    expect(server.arrived[3], 100);
    expect(server.asked.last, 'POST media/m1/complete');

    // Once sent, nothing is remembered: the next one is a new file.
    expect(await send(server, blobs), 'm2');
  });

  test('an upload the server forgot starts over', () async {
    final server = _Server()..cut = {2};
    final blobs = MemoryBlobs();
    await expectLater(send(server, blobs), throwsA(isA<AuthFailure>()));
    server
      ..cut = {}
      ..forgotten = true;
    expect(await send(server, blobs), 'm2');
  });
}
