import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/crypto/crypto_engine.dart';
import '../../core/network/api_client.dart';
import '../../demo/demo_mode.dart';
import '../account/account_repository.dart';
import '../keys/device_keys.dart';
import 'data/auth_repository.dart';
import 'data/demo_auth_repository.dart';
import 'data/google_token_source.dart';
import 'data/remote_auth_repository.dart';
import 'data/session_store.dart';

sealed class AuthState {
  const AuthState();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class SignedOut extends AuthState {
  const SignedOut([this.failure]);

  final AuthFailureReason? failure;
}

class NeedsUsername extends AuthState {
  const NeedsUsername([this.suggestedName]);

  final String? suggestedName;
}

class SignedIn extends AuthState {
  const SignedIn(this.account);

  final Account account;
}

const _googleClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (ref.watch(demoModeProvider)) return DemoAuthRepository();
  return RemoteAuthRepository(
    api: ref.watch(apiClientProvider),
    google: PluginGoogleTokenSource(_googleClientId),
    store: const SecureSessionStore(),
    platform: kIsWeb
        ? 'web'
        : defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android',
  );
});

final cryptoEngineProvider = FutureProvider<CryptoEngine?>(
  (ref) => loadCryptoEngine(),
);

/// Null in the demo and if the encryption library cannot be loaded.
final deviceKeysProvider = FutureProvider<DeviceKeys?>((ref) async {
  final session = ref.watch(authRepositoryProvider);
  if (session is! RemoteAuthRepository) return null;
  final engine = await ref.watch(cryptoEngineProvider.future);
  return engine == null
      ? null
      : DeviceKeys(
          session: session,
          engine: engine,
          store: const SecureSessionStore(),
        );
});

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    if (repository is RemoteAuthRepository) {
      repository.onSessionEnded = () => state = const SignedOut();
    }
    if (!repository.isConfigured) {
      return const SignedOut(AuthFailureReason.notConfigured);
    }
    _restore(repository);
    return const AuthLoading();
  }

  Future<void> _restore(AuthRepository repository) async {
    try {
      final session = await repository.restore();
      state = session == null ? const SignedOut() : _from(session);
    } on AuthFailure catch (error) {
      state = SignedOut(error.reason);
    } on Exception {
      state = const SignedOut(AuthFailureReason.server);
    }
  }

  AuthState _from(AuthSession session) {
    final account = session.account;
    if (account == null) return NeedsUsername(session.suggestedName);
    _publishKeys();
    return SignedIn(account);
  }

  /// Not waited for: a failure is retried at the next start.
  Future<void> _publishKeys() async {
    try {
      final keys = await ref.read(deviceKeysProvider.future);
      await keys?.ensurePublished();
    } on Exception {
      // Nothing is logged: an error here may concern key material.
    }
  }

  Future<void> signIn() async {
    state = const AuthLoading();
    try {
      state = _from(await _repository.signInWithGoogle());
    } on AuthFailure catch (error) {
      state = SignedOut(
        error.reason == AuthFailureReason.cancelled ? null : error.reason,
      );
    } on Exception {
      state = const SignedOut(AuthFailureReason.server);
    }
  }

  Future<UsernameStatus> checkUsername(String username) =>
      _repository.checkUsername(username);

  /// Throws [AuthFailure] so the form can stay open and explain.
  Future<void> createProfile(String username, String displayName) async {
    state = SignedIn(await _repository.createProfile(username, displayName));
    _publishKeys();
  }

  /// Throws [AuthFailure] so the form can stay open and explain.
  Future<void> updateProfile({
    required String displayName,
    required String username,
    required String bio,
  }) async {
    state = SignedIn(
      await ref
          .read(accountRepositoryProvider)
          .updateProfile(
            displayName: displayName,
            username: username,
            bio: bio,
          ),
    );
  }

  Future<void> signOut() async {
    await _repository.signOut();
    state = const SignedOut();
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
