import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('gudvib/battery');

/// The phone's power saving, which can hold back what arrives while the
/// application is closed.
class BatterySaving {
  const BatterySaving();

  /// False when the phone may put the application to sleep; null where there
  /// is nothing to say (not an Android phone).
  Future<bool?> free() async {
    try {
      return await _channel.invokeMethod<bool>('free');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// The system's own question.
  Future<void> ask() async {
    try {
      await _channel.invokeMethod<void>('ask');
    } on MissingPluginException {
      // Nothing to ask.
    } on PlatformException {
      // As above.
    }
  }
}

final batterySavingProvider = Provider<BatterySaving>(
  (ref) => const BatterySaving(),
);
