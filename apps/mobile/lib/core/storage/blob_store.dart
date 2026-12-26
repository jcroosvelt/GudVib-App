import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../features/auth/data/session_store.dart';
import 'raw_blobs_io.dart' if (dart.library.js_interop) 'raw_blobs_web.dart';

/// Room for large things kept on the device, such as voice notes.
abstract interface class BlobStore {
  Future<void> put(String key, Uint8List bytes);

  Future<Uint8List?> get(String key);

  Future<void> delete(String key);
}

/// Files on a phone, IndexedDB in a browser.
BlobStore deviceBlobs(SessionStore keys) => SealedBlobs(rawBlobs(), keys);

/// Encrypts with AES-256-GCM before writing; the key stays in the protected
/// store.
class SealedBlobs implements BlobStore {
  SealedBlobs(this._raw, this._keys);

  static const _keyName = 'gudvib.blobkey';

  final BlobStore _raw;
  final SessionStore _keys;
  final _cipher = AesGcm.with256bits();
  SecretKey? _key;

  Future<SecretKey> _secret() async {
    if (_key != null) return _key!;
    var saved = await _keys.read(_keyName);
    if (saved == null) {
      final random = Random.secure();
      saved = base64.encode(List.generate(32, (_) => random.nextInt(256)));
      await _keys.write(_keyName, saved);
    }
    return _key = SecretKey(base64.decode(saved));
  }

  @override
  Future<void> put(String key, Uint8List bytes) async {
    // The name is authenticated too: a blob cannot be swapped for another.
    final box = await _cipher.encrypt(
      bytes,
      secretKey: await _secret(),
      aad: utf8.encode(key),
    );
    await _raw.put(key, box.concatenation());
  }

  @override
  Future<Uint8List?> get(String key) async {
    final sealed = await _raw.get(key);
    if (sealed == null) return null;
    try {
      final clear = await _cipher.decrypt(
        SecretBox.fromConcatenation(
          sealed,
          nonceLength: _cipher.nonceLength,
          macLength: _cipher.macAlgorithm.macLength,
        ),
        secretKey: await _secret(),
        aad: utf8.encode(key),
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      return null;
    }
  }

  @override
  Future<void> delete(String key) => _raw.delete(key);
}
