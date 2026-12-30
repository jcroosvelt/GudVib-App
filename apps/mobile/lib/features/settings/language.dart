import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/data/session_store.dart';

/// The languages the app speaks, each named in itself.
const languages = {
  'fr': 'Français',
  'en': 'English',
  'es': 'Español',
  'pt': 'Português',
};

const _key = 'gudvib.language';

/// The language to write in where no screen says it: the chosen one, else the
/// phone's, else English.
Future<Locale> savedLanguage(SessionStore store) async {
  final chosen = await store.read(_key);
  final code = chosen ?? PlatformDispatcher.instance.locale.languageCode;
  return Locale(languages.containsKey(code) ? code : 'en');
}

/// The language chosen in the settings; null follows the system.
class LanguageController extends Notifier<Locale?> {
  final _store = const SecureSessionStore();

  @override
  Locale? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    try {
      final code = await _store.read(_key);
      if (ref.mounted && languages.containsKey(code)) state = Locale(code!);
    } on Exception {
      // No storage here (tests): the system language stays.
    }
  }

  Future<void> choose(String? code) async {
    state = code == null ? null : Locale(code);
    try {
      code == null ? await _store.delete(_key) : await _store.write(_key, code);
    } on Exception {
      // The choice then lasts until the app closes.
    }
  }
}

final languageProvider = NotifierProvider<LanguageController, Locale?>(
  LanguageController.new,
);
