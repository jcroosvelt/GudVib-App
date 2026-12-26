// The real library, called from Dart. Build it first:
// `infra/build-env/build-crypto.sh host`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/crypto/mls_client.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/keys/device_keys.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fakes.dart';

const _library = '../../packages/crypto/target/release/libgudvib_crypto.so';

void main() {
  late CryptoEngine engine;

  setUpAll(() async {
    final path = File(_library).absolute.path;
    engine =
        await loadCryptoEngine(path) ??
        (throw StateError('Build it: infra/build-env/build-crypto.sh host'));
  });

  MlsClient device(String identity) =>
      MlsClient(engine: engine, store: MemoryStore(), identity: identity);

  Future<Map<String, Object?>> contact(MlsClient client) async {
    await client.create();
    final made = await client.run({
      'op': 'keyPackages',
      'count': 1,
      'lastResort': false,
    });
    return {
      'identity': client.identity,
      'signatureKey': made['signatureKey'],
      'data': (made['keyPackages']! as List).single,
    };
  }

  test('two devices exchange an encrypted message', () async {
    final alice = device('u1:a');
    final bob = device('u2:b');
    final group = base64.encode(utf8.encode('chat'));
    await alice.create();
    await alice.run({'op': 'createGroup', 'groupId': group});
    final added = await alice.run({
      'op': 'add',
      'groupId': group,
      'contacts': [await contact(bob)],
    });
    final ours = await alice.run({
      'op': 'commit',
      'groupId': group,
      'accepted': true,
    });
    final theirs = await bob.run({'op': 'join', 'welcome': added['welcome']});
    expect(theirs['safetyNumber'], ours['safetyNumber']);

    final sent = await alice.run({
      'op': 'encrypt',
      'groupId': group,
      'plaintext': base64.encode(utf8.encode('Salut 👋')),
    });
    final read = await bob.run({
      'op': 'process',
      'groupId': group,
      'message': sent['message'],
    });
    expect(
      utf8.decode(base64.decode(read['plaintext']! as String)),
      'Salut 👋',
    );
    await expectLater(
      bob.run({'op': 'process', 'groupId': group, 'message': sent['message']}),
      throwsA(isA<MlsFailure>()),
    );
  });

  test(
    'public keys are published and private ones stay on the device',
    () async {
      final uploads = <Map<String, Object?>>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('auth/google')) {
          return http.Response(
            jsonEncode({
              'accessToken': 'a',
              'refreshToken': 'r',
              'deviceId': 'd',
            }),
            200,
          );
        }
        if (request.method == 'PUT') {
          uploads.add(jsonDecode(request.body) as Map<String, Object?>);
          return http.Response('{}', 200);
        }
        return http.Response(
          jsonEncode({
            'identity': 'u:d',
            'published': uploads.isNotEmpty,
            'available': uploads.isEmpty ? 0 : 25,
            'hasLastResort': uploads.isNotEmpty,
          }),
          200,
        );
      });
      final store = MemoryStore();
      final session = RemoteAuthRepository(
        api: ApiClient(client, Uri.parse('https://api.example')),
        google: FakeGoogle(),
        store: store,
        platform: 'android',
      );
      await session.signInWithGoogle();
      final keys = DeviceKeys(session: session, engine: engine, store: store);
      await keys.ensurePublished();
      await keys.ensurePublished();

      expect(uploads, hasLength(1));
      expect(uploads.single.keys.toSet(), {
        'identityKey',
        'keyPackages',
        'lastResort',
      });
      expect(uploads.single['keyPackages'], hasLength(25));
      expect(
        base64.decode(uploads.single['identityKey']! as String),
        hasLength(32),
      );
      final state = store.values['gudvib.mls.u:d']!;
      expect(jsonEncode(uploads.single), isNot(contains(state)));
    },
  );
}
