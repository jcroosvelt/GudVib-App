import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

import '../../l10n/app_localizations.dart';
import '../settings/language.dart';
import '../settings/preferences.dart';

/// Fingerprint or face, as the phone offers it. The app never sees either.
abstract interface class Biometrics {
  Future<bool> available();

  Future<bool> confirm(String reason);

  /// Whether the phone itself is locked by a code, a pattern or the like.
  Future<bool> hasScreenLock();

  /// Asks to unlock the phone, by its code as well as by a finger: the way
  /// back in for who forgot the code of the application.
  Future<bool> confirmOwner(String reason);
}

class PhoneBiometrics implements Biometrics {
  const PhoneBiometrics({this.language, this.disguised = false});

  /// Chosen in the application; null follows the phone.
  final Locale? language;

  /// Behind another icon, the window of the phone does not name GudVib.
  final bool disguised;

  /// The window of the phone, in the words of the application.
  List<AndroidAuthMessages> get _messages {
    final wanted = language ?? PlatformDispatcher.instance.locale;
    final l10n = lookupAppLocalizations(
      AppLocalizations.supportedLocales.firstWhere(
        (locale) => locale.languageCode == wanted.languageCode,
        orElse: () => const Locale('fr'),
      ),
    );
    return [
      AndroidAuthMessages(
        signInTitle: disguised ? l10n.unlock : l10n.unlockTitle,
        signInHint: l10n.unlockHint,
        cancelButton: l10n.cancel,
      ),
    ];
  }

  @override
  Future<bool> available() async {
    if (kIsWeb) return false;
    try {
      return (await LocalAuthentication().getAvailableBiometrics()).isNotEmpty;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> confirm(String reason) async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: reason,
        authMessages: _messages,
        biometricOnly: true,
      );
    } on Exception {
      // Refused or cancelled: the code remains.
      return false;
    }
  }

  @override
  Future<bool> hasScreenLock() async {
    if (kIsWeb) return false;
    try {
      return await LocalAuthentication().isDeviceSupported();
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> confirmOwner(String reason) async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: reason,
        authMessages: _messages,
      );
    } on Exception {
      return false;
    }
  }
}

/// Whether the icon on the home screen passes for something else.
bool disguisedIcon(String icon) =>
    const ['Notes', 'Calc', 'Weather'].contains(icon);

final biometricsProvider = Provider<Biometrics>(
  (ref) => PhoneBiometrics(
    language: ref.watch(languageProvider),
    disguised: disguisedIcon(
      ref.watch(preferencesProvider.select((p) => p.appIcon)),
    ),
  ),
);
