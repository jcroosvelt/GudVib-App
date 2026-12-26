import 'dart:convert';

import '../../features/auth/data/session_store.dart';
import 'crypto_engine.dart';

/// A refused operation. Carries a code only, never content or keys.
class MlsFailure implements Exception {
  MlsFailure(this.code);

  final String code;

  @override
  String toString() => 'MlsFailure($code)';
}

/// The MLS state of one device, kept in protected storage.
///
/// Operations run one at a time, and the new state is saved before the result
/// is returned: keys that were used or published are never forgotten.
class MlsClient {
  MlsClient({
    required this.engine,
    required this.store,
    required this.identity,
  });

  final CryptoEngine engine;
  final SessionStore store;

  /// `user:device`, as given by the server.
  final String identity;

  Future<Object?> _queue = Future.value();

  String get _key => 'gudvib.mls.$identity';

  Future<bool> get exists async => await store.read(_key) != null;

  Future<Map<String, Object?>> create() =>
      _run({'op': 'init', 'identity': identity}, fresh: true);

  /// Runs an operation of `packages/crypto` on this device's state.
  Future<Map<String, Object?>> run(Map<String, Object?> request) =>
      _run(request);

  Future<Map<String, Object?>> _run(
    Map<String, Object?> request, {
    bool fresh = false,
  }) {
    final next = _queue.then(
      (_) => exclusive(_key, () async {
        final state = fresh ? null : await store.read(_key);
        if (!fresh && state == null) throw MlsFailure('no_identity');
        final response = jsonDecode(
          utf8.decode(
            engine(utf8.encode(jsonEncode({...request, 'state': ?state}))),
          ),
        );
        if (response is! Map<String, Object?> || response['ok'] != true) {
          final code = response is Map ? response['error'] : null;
          throw MlsFailure(code is String ? code : 'internal');
        }
        await store.write(_key, response['state']! as String);
        return response['result']! as Map<String, Object?>;
      }),
    );
    _queue = next.then<Object?>((_) => null, onError: (_) => null);
    return next;
  }
}
