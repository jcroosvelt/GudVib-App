import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// The icons of the home screen. The ids are the aliases of the Android
/// manifest.
const appIcons = <(String, IconData, Color)>[
  ('Default', Icons.chat_bubble, Color(0xFF0B45E6)),
  ('Night', Icons.chat_bubble, Color(0xFF101A45)),
  ('Violet', Icons.chat_bubble, Color(0xFF6A23D9)),
  ('Notes', Icons.sticky_note_2, Color(0xFFF2B705)),
  ('Calc', Icons.calculate, Color(0xFF2B2B2E)),
  ('Weather', Icons.wb_cloudy, Color(0xFF2196F3)),
];

/// Only Android lets an application change its own icon this way.
bool get canChangeIcon =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

String appIconName(AppLocalizations l10n, String id) => switch (id) {
  'Notes' => l10n.iconNotes,
  'Calc' => l10n.iconCalculator,
  'Weather' => l10n.iconWeather,
  _ => 'GudVib',
};

/// True once the phone has taken the new icon.
Future<bool> setAppIcon(String id) async {
  try {
    await const MethodChannel('gudvib/icon').invokeMethod<void>('set', id);
    return true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
