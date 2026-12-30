import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../../auth/data/session_store.dart';
import '../../settings/data/media_rules.dart';
import 'media_models.dart';
import 'media_platform.dart';

const _key = 'gudvib.gallery';
const _remembered = 1000;

/// Files being copied, so that one is never copied twice at once.
final _busy = <String>{};

/// Copies a file received to the phone's gallery, once, when [rules] ask for
/// it. Documents and sounds never go there.
Future<void> keepInGallery(
  MediaRef ref,
  MediaRules rules,
  Future<Uint8List?> Function() load, {
  SessionStore store = const SecureSessionStore(),
}) async {
  if (kIsWeb || ref.file || !rules.allows(ref) || !_busy.add(ref.id)) return;
  try {
    final raw = await store.read(_key);
    final done = raw == null
        ? <String>[]
        : (jsonDecode(raw) as List).cast<String>();
    if (done.contains(ref.id)) return;
    final bytes = await load();
    if (bytes == null || !await saveToDevice(bytes, ref.mime)) return;
    done.add(ref.id);
    if (done.length > _remembered) done.removeAt(0);
    await store.write(_key, jsonEncode(done));
  } on Exception {
    // No room, no permission: it stays readable in the application.
  } finally {
    _busy.remove(ref.id);
  }
}
