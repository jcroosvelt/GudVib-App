import 'dart:convert';

import '../storage/blob_store.dart';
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
    this.blobs,
  });

  final CryptoEngine engine;
  final SessionStore store;

  /// Where the state goes once a large group makes it too big for [store].
  final BlobStore? blobs;

  /// `user:device`, as given by the server.
  final String identity;

  /// Above this the state is kept in [blobs], and [store] only says so.
  static const _large = 200000;
  static const _elsewhere = 'blob';

  Future<String?> _read() async {
    final saved = await store.read(_key);
    if (saved != _elsewhere) return saved;
    final bytes = await blobs?.get(_key);
    return bytes == null ? null : utf8.decode(bytes);
  }

  Future<void> _write(String state) async {
    final files = blobs;
    if (files == null || state.length <= _large) {
      return store.write(_key, state);
    }
    // The file first: the marker never points to nothing.
    await files.put(_key, utf8.encode(state));
    await store.write(_key, _elsewhere);
  }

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
        final state = fresh ? null : await _read();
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
        await _write(response['state']! as String);
        return response['result']! as Map<String, Object?>;
      }),
    );
    _queue = next.then<Object?>((_) => null, onError: (_) => null);
    return next;
  }
}
