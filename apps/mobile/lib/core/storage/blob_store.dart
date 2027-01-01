import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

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
    final job = (await (await _secret()).extractBytes(), key, bytes);
    await _raw.put(
      key,
      bytes.length > _besideFrom ? await compute(_lock, job) : await _lock(job),
    );
  }

  @override
  Future<Uint8List?> get(String key) async {
    final sealed = await _raw.get(key);
    if (sealed == null) return null;
    final job = (await (await _secret()).extractBytes(), key, sealed);
    return sealed.length > _besideFrom ? compute(_unlock, job) : _unlock(job);
  }

  @override
  Future<void> delete(String key) => _raw.delete(key);
}

/// A large file is encrypted beside the screen, which stays alive.
const _besideFrom = 1 << 20;

Future<Uint8List> _lock((List<int>, String, Uint8List) job) async {
  final (key, name, bytes) = job;
  // The name is authenticated too: a blob cannot be swapped for another.
  final box = await AesGcm.with256bits().encrypt(
    bytes,
    secretKey: SecretKey(key),
    aad: utf8.encode(name),
  );
  return box.concatenation();
}

Future<Uint8List?> _unlock((List<int>, String, Uint8List) job) async {
  final (key, name, sealed) = job;
  final cipher = AesGcm.with256bits();
  try {
    final clear = await cipher.decrypt(
      SecretBox.fromConcatenation(
        sealed,
        nonceLength: cipher.nonceLength,
        macLength: cipher.macAlgorithm.macLength,
      ),
      secretKey: SecretKey(key),
      aad: utf8.encode(name),
    );
    // Not copied again: a video is large.
    return clear is Uint8List ? clear : Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError {
    return null;
  }
}
