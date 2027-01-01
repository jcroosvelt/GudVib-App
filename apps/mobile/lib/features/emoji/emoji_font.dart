// The present-day emoji drawings, which an older phone does not have: fetched
// once from the site, then kept on the phone. Nothing is added to the weight
// of the application.
import 'dart:async';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/network/connection.dart';
import '../../core/storage/raw_blobs_io.dart'
    if (dart.library.js_interop) '../../core/storage/raw_blobs_web.dart';
import '../settings/data/media_rules.dart';

/// The family name the theme falls back on.
const emojiFamily = 'GudEmoji';

/// Its size, said before it is fetched on mobile data.
const emojiFontMegabytes = 11;

const _address = 'https://gudvib-app.vercel.app/fonts/noto-emoji-2047.ttf';
const _key = 'gudvib.emoji.font';
const _digest =
    '93cdc4ee9aa40e2afceecc63da0ca05ec7aab4bec991ece51a6b52389f48a477';

enum EmojiFontState { absent, loading, ready }

class EmojiFont extends Notifier<EmojiFontState> {
  @override
  EmojiFontState build() {
    unawaited(Future.microtask(_restore));
    return EmojiFontState.absent;
  }

  Future<void> _restore() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final kept = await rawBlobs().get(_key);
      if (kept != null) return await _use(kept);
      // On Wi-Fi it costs nothing; otherwise the person is asked.
      if (await ref.read(networkProvider)() == NetworkKind.wifi) {
        await fetch();
      }
    } catch (_) {
      // The phone's own drawings stay.
    }
  }

  Future<void> fetch() async {
    if (state != EmojiFontState.absent) return;
    state = EmojiFontState.loading;
    try {
      final answer = await http
          .get(Uri.parse(_address))
          .timeout(const Duration(minutes: 4));
      final bytes = answer.bodyBytes;
      // Only the very file that was chosen is ever read as a font.
      final sum = await Sha256().hash(bytes);
      final hex = [
        for (final b in sum.bytes) b.toRadixString(16).padLeft(2, '0'),
      ].join();
      if (hex != _digest) throw StateError('not the file');
      await rawBlobs().put(_key, bytes);
      await _use(bytes);
    } catch (_) {
      if (ref.mounted) state = EmojiFontState.absent;
    }
  }

  Future<void> _use(Uint8List bytes) async {
    final loader = FontLoader(emojiFamily)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    if (ref.mounted) state = EmojiFontState.ready;
  }
}

final emojiFontProvider = NotifierProvider<EmojiFont, EmojiFontState>(
  EmojiFont.new,
);
