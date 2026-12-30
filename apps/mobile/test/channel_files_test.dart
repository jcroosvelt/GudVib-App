import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/channels/channels_repository.dart';
import 'package:gudvib/features/media/data/media_cipher.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fakes.dart';

void main() {
  test('a file once shown stays after the server has dropped it', () async {
    final clear = Uint8List.fromList(List.generate(3000, (i) => i % 251));
    final (:sealed, :key) = await sealMedia(clear);
    var gone = false;
    var downloads = 0;
    final server = MockClient((request) async {
      final path = request.url.path.replaceFirst('/v1/', '');
      if (path == 'auth/google') {
        return http.Response(
          jsonEncode({
            'accessToken': 'a',
            'refreshToken': 'r',
            'deviceId': 'd1',
          }),
          200,
        );
      }
      if (path == 'media/f1') {
        return gone
            ? http.Response('{}', 404)
            : http.Response(jsonEncode({'url': 'media/content/f1'}), 200);
      }
      downloads++;
      return http.Response.bytes(sealed, 200);
    });
    final store = MemoryStore();
    final session = RemoteAuthRepository(
      api: ApiClient(server, Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: store,
      platform: 'android',
    );
    await session.signInWithGoogle();
    final blobs = SealedBlobs(MemoryBlobs(), store);
    final ref = MediaRef(
      id: 'f1',
      key: base64.encode(key),
      mime: 'image/jpeg',
      size: clear.length,
      width: 1,
      height: 1,
    );

    await ChannelsRepository(session, blobs).keepFile(ref, allowed: true);
    gone = true;
    // Read again after the application was closed.
    expect(await ChannelsRepository(session, blobs).mediaBytes(ref), clear);
    expect(downloads, 1);
  });
}
