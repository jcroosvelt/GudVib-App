// Files are encrypted on the device, block by block, with a key used once.
// The construction is STREAM (Hoang, Reyhanitabar, Rogaway, Vizár), as in
// Google Tink's streaming AEAD: each AES-256-GCM block carries its position and
// whether it is the last one, so none can be moved, dropped or cut off.
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

const mediaBlockBytes = 1 << 20;
const _tagBytes = 16;

/// Size once encrypted, for a file of [size] bytes.
int sealedSize(int size) => size + (size / mediaBlockBytes).ceil() * _tagBytes;

final _cipher = AesGcm.with256bits();

/// Position in 11 bytes, then 1 for the last block.
Uint8List _nonce(int block, bool last) {
  final nonce = Uint8List(12);
  ByteData.sublistView(nonce).setUint32(7, block);
  nonce[11] = last ? 1 : 0;
  return nonce;
}

Future<({Uint8List sealed, Uint8List key})> sealMedia(Uint8List clear) async {
  if (clear.isEmpty) throw ArgumentError('empty file');
  final random = Random.secure();
  final key = Uint8List.fromList(List.generate(32, (_) => random.nextInt(256)));
  final secret = SecretKey(key);
  final sealed = Uint8List(sealedSize(clear.length));
  var out = 0;
  for (var block = 0, at = 0; at < clear.length; block++) {
    final end = min(at + mediaBlockBytes, clear.length);
    final box = await _cipher.encrypt(
      Uint8List.sublistView(clear, at, end),
      secretKey: secret,
      nonce: _nonce(block, end == clear.length),
    );
    sealed.setAll(out, box.cipherText);
    out += box.cipherText.length;
    sealed.setAll(out, box.mac.bytes);
    out += _tagBytes;
    at = end;
  }
  return (sealed: sealed, key: key);
}

/// Null when the file was altered or the key is not its own.
Future<Uint8List?> openMedia(Uint8List sealed, Uint8List key, int size) async {
  if (size <= 0 || sealed.length != sealedSize(size)) return null;
  final secret = SecretKey(key);
  final clear = Uint8List(size);
  var at = 0;
  try {
    for (var block = 0, out = 0; out < size; block++) {
      final length = min(mediaBlockBytes, size - out);
      final part = await _cipher.decrypt(
        SecretBox(
          Uint8List.sublistView(sealed, at, at + length),
          nonce: _nonce(block, out + length == size),
          mac: Mac(
            Uint8List.sublistView(sealed, at + length, at + length + _tagBytes),
          ),
        ),
        secretKey: secret,
      );
      clear.setAll(out, part);
      out += length;
      at += length + _tagBytes;
    }
  } on SecretBoxAuthenticationError {
    return null;
  }
  return clear;
}
