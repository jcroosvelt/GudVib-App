import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Fingerprint or face, as the phone offers it. The app never sees either.
abstract interface class Biometrics {
  Future<bool> available();

  Future<bool> confirm(String reason);
}

class PhoneBiometrics implements Biometrics {
  const PhoneBiometrics();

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
        biometricOnly: true,
      );
    } on Exception {
      // Refused or cancelled: the code remains.
      return false;
    }
  }
}

final biometricsProvider = Provider<Biometrics>(
  (ref) => const PhoneBiometrics(),
);
