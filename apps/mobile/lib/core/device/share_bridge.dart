import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A file another application handed over, copied in the cache.
typedef SharedFile = ({String path, String name, String mime});

/// What was shared to GudVib and waits to be sent.
class SharedIn {
  const SharedIn({
    this.text = '',
    this.files = const [],
    this.chat,
    this.open,
    this.missed = 0,
  });

  final String text;
  final List<SharedFile> files;

  /// The conversation chosen in the share menu, if one was.
  final String? chat;

  /// A shortcut of the widget: 'message', 'status' or 'call'.
  final String? open;

  /// How many could not be read.
  final int missed;

  bool get empty => text.isEmpty && files.isEmpty;
}

/// A conversation offered in the share menu of other applications.
typedef ShareTarget = ({String id, String name, Uint8List? photo});

abstract class ShareBridge {
  /// What was shared since last asked, once.
  Future<SharedIn?> take();

  /// Replaces the conversations of the share menu.
  Future<void> recent(List<ShareTarget> chats);
}

class _AndroidShare implements ShareBridge {
  static const _channel = MethodChannel('gudvib/share');

  @override
  Future<SharedIn?> take() async {
    try {
      final taken = await _channel.invokeMapMethod<String, Object?>('take');
      if (taken == null) return null;
      return SharedIn(
        text: taken['text'] as String? ?? '',
        files: [
          for (final file in taken['files'] as List? ?? const [])
            (
              path: (file as Map)['path'] as String,
              name: file['name'] as String,
              mime: file['mime'] as String,
            ),
        ],
        chat: taken['chat'] as String?,
        open: taken['open'] as String?,
        missed: taken['missed'] as int? ?? 0,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> recent(List<ShareTarget> chats) async {
    try {
      await _channel.invokeMethod<Object?>('recent', [
        for (final chat in chats)
          {'id': chat.id, 'name': chat.name, 'photo': chat.photo},
      ]);
    } on MissingPluginException {
      // Not there in a background run.
    } on PlatformException {
      // Refused by the phone: the share menu then has no chats.
    }
  }
}

/// Null where nothing can be shared to the application.
final shareBridgeProvider = Provider<ShareBridge?>(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? _AndroidShare()
      : null,
);
