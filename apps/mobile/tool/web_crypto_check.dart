// Checks the encryption in a real browser:
//   infra/build-env/build-crypto.sh web
//   flutter build web -t tool/web_crypto_check.dart
// then serve build/web and read the console.
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/crypto/mls_client.dart';
import 'package:gudvib/features/auth/data/session_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final engine =
        await loadCryptoEngine() ?? (throw StateError('library not loaded'));
    const store = SecureSessionStore();
    final run = DateTime.now().microsecondsSinceEpoch;
    final alice = MlsClient(engine: engine, store: store, identity: 'a$run:1');
    final bob = MlsClient(engine: engine, store: store, identity: 'b$run:1');
    final group = base64.encode(utf8.encode('check'));
    await alice.create();
    await bob.create();
    final made = await bob.run({
      'op': 'keyPackages',
      'count': 1,
      'lastResort': false,
    });
    await alice.run({'op': 'createGroup', 'groupId': group});
    final added = await alice.run({
      'op': 'add',
      'groupId': group,
      'contacts': [
        {
          'identity': bob.identity,
          'signatureKey': made['signatureKey'],
          'data': (made['keyPackages']! as List).single,
        },
      ],
    });
    await alice.run({'op': 'commit', 'groupId': group, 'accepted': true});
    await bob.run({'op': 'join', 'welcome': added['welcome']});
    // Several at once: the lock and the queue keep them in order.
    final sent = await Future.wait([
      for (var i = 0; i < 3; i++)
        alice.run({
          'op': 'encrypt',
          'groupId': group,
          'plaintext': base64.encode(utf8.encode('message $i')),
        }),
    ]);
    final read = <String>[];
    for (final message in sent) {
      final result = await bob.run({
        'op': 'process',
        'groupId': group,
        'message': message['message'],
      });
      read.add(utf8.decode(base64.decode(result['plaintext']! as String)));
    }
    debugPrint('CRYPTO-CHECK ok ${read.join(', ')}');
  } catch (error) {
    debugPrint('CRYPTO-CHECK failed $error');
  }
  runApp(const SizedBox());
}
