import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('gudvib/widget');

/// Hands the home screen what its widget shows. A plugin, so that it also works
/// while the application is closed.
Future<void> showOnHomeScreen(Map<String, Object?> content) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _channel.invokeMethod<Object?>('show', jsonEncode(content));
  } on MissingPluginException {
    // Tests.
  } on PlatformException {
    // Refused by the phone: the widget keeps what it had.
  }
}
