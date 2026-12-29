import 'package:google_sign_in/google_sign_in.dart';

import 'auth_repository.dart';

/// OAuth "Web" client id of this build.
const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

Future<void>? _initialised;

/// The plugin is set up once, whoever asks first (sign-in or backup).
Future<void> initialiseGoogle([String clientId = googleServerClientId]) =>
    _initialised ??= GoogleSignIn.instance.initialize(serverClientId: clientId);

/// Gets an ID token from Google. Behind an interface so tests need no device.
abstract interface class GoogleTokenSource {
  bool get isSupported;

  Future<String> idToken();

  Future<void> signOut();
}

class PluginGoogleTokenSource implements GoogleTokenSource {
  PluginGoogleTokenSource(this.serverClientId);

  /// OAuth "Web" client id: the audience the server checks.
  final String serverClientId;

  Future<void> _initialise() => initialiseGoogle(serverClientId);

  @override
  bool get isSupported =>
      serverClientId.isNotEmpty && GoogleSignIn.instance.supportsAuthenticate();

  @override
  Future<String> idToken() async {
    try {
      await _initialise();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw AuthFailure(AuthFailureReason.notConfigured);
      return token;
    } on GoogleSignInException catch (error) {
      throw AuthFailure(
        error.code == GoogleSignInExceptionCode.canceled
            ? AuthFailureReason.cancelled
            : AuthFailureReason.server,
      );
    }
  }

  @override
  Future<void> signOut() async {
    await _initialise();
    await GoogleSignIn.instance.signOut();
  }
}
