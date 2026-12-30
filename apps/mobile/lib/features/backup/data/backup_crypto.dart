// The history sealed under a random key that only its owner holds: gzip, then
// AES-256-GCM. The account is bound to it, so a copy cannot be passed off as
// another's.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';

/// Largest sealed copy the server takes.
const maxBackupBytes = 3 * 1024 * 1024;

/// Without the letters and digits that look alike (I, L, O, U).
const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
final _cipher = AesGcm.with256bits();

Uint8List newBackupKey() {
  final random = Random.secure();
  return Uint8List.fromList(List.generate(32, (_) => random.nextInt(256)));
}

/// 52 characters in groups of four, to be written down.
String formatBackupKey(Uint8List key) {
  final text = StringBuffer();
  var bits = 0, value = 0;
  for (final byte in key) {
    value = ((value << 8) | byte) & 0xFFFF;
    bits += 8;
    while (bits >= 5) {
      text.write(_alphabet[(value >> (bits - 5)) & 31]);
      bits -= 5;
    }
  }
  if (bits > 0) text.write(_alphabet[(value << (5 - bits)) & 31]);
  return RegExp('.{1,4}')
      .allMatches(text.toString())
      .map((m) => m[0])
      .join(' ');
}

/// Null when this cannot be a key. Spaces, dashes and case do not matter.
Uint8List? parseBackupKey(String text) {
  final clean = text
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');
  if (clean.length != 52) return null;
  final key = <int>[];
  var bits = 0, value = 0;
  for (final char in clean.split('')) {
    final index = _alphabet.indexOf(char);
    if (index < 0) return null;
    value = ((value << 5) | index) & 0xFFFF;
    bits += 5;
    if (bits >= 8) {
      key.add((value >> (bits - 8)) & 0xFF);
      bits -= 8;
    }
  }
  return Uint8List.fromList(key);
}

List<int> _about(String account) => utf8.encode('gudvib-backup-v1:$account');

Future<Uint8List> sealBackup(
  List<Object?> history,
  Uint8List key,
  String account,
) async {
  final clear = const GZipEncoder().encodeBytes(
    utf8.encode(jsonEncode(history)),
  );
  final box = await _cipher.encrypt(
    clear,
    secretKey: SecretKey(key),
    aad: _about(account),
  );
  return box.concatenation();
}

/// Null when the key is not the one that sealed it, or the copy was altered.
Future<List<Object?>?> openBackup(
  Uint8List sealed,
  Uint8List key,
  String account,
) async {
  try {
    final box = SecretBox.fromConcatenation(
      sealed,
      nonceLength: _cipher.nonceLength,
      macLength: _cipher.macAlgorithm.macLength,
    );
    final clear = await _cipher.decrypt(
      box,
      secretKey: SecretKey(key),
      aad: _about(account),
    );
    return jsonDecode(utf8.decode(const GZipDecoder().decodeBytes(clear)))
        as List<Object?>;
  } on SecretBoxAuthenticationError {
    return null;
  } on Exception {
    return null;
  } on ArgumentError {
    return null;
  }
}
