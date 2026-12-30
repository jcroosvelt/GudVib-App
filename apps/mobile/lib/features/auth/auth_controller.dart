import 'package:flutter/foundation.dart';

import '../../core/storage/wipe_device.dart';
import '../lock/app_lock.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/crypto/crypto_engine.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/blob_store.dart';
import '../../demo/demo_mode.dart';
import '../account/account_repository.dart';
import '../keys/device_keys.dart';
import 'data/account_slots.dart';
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

/// A new installation of an account protected by its code.
class NeedsPin extends AuthState {
  const NeedsPin([this.failure]);

  final AuthFailureReason? failure;
}

/// The profile exists but has no two-factor code yet.
class NeedsNewPin extends AuthState {
  const NeedsNewPin(this.account);

  final Account account;
}

class SignedIn extends AuthState {
  const SignedIn(this.account);

  final Account account;
}

/// Where the list of accounts and each session are kept.
final accountStoreProvider = Provider<SessionStore>(
  (ref) => const SecureSessionStore(),
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (ref.watch(demoModeProvider)) return DemoAuthRepository();
  return RemoteAuthRepository(
    api: ref.watch(apiClientProvider),
    google: PluginGoogleTokenSource(googleServerClientId),
    store: SlotStore(ref.watch(accountStoreProvider)),
    cache: deviceBlobs(const SecureSessionStore()),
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
          blobs: deviceBlobs(const SecureSessionStore()),
        );
});

class AuthController extends Notifier<AuthState> {
  /// The account was just created and has no code yet.
  var _newAccount = false;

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
      _newAccount = session?.account == null && (session?.needsPin ?? false);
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
    _remember(account);
    return session.needsPin ? NeedsNewPin(account) : SignedIn(account);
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

  Future<void> signIn({String? pin, bool forgotPin = false}) async {
    state = const AuthLoading();
    try {
      final session = await _repository.signInWithGoogle(
        pin: pin,
        forgotPin: forgotPin,
      );
      _newAccount = session.account == null && session.needsPin;
      state = _from(session);
    } on AuthFailure catch (error) {
      state = switch (error.reason) {
        AuthFailureReason.pinRequired => const NeedsPin(),
        AuthFailureReason.pinWrong ||
        AuthFailureReason.pinLocked ||
        AuthFailureReason.pinResetPending => NeedsPin(error.reason),
        AuthFailureReason.cancelled => const SignedOut(),
        _ => SignedOut(error.reason),
      };
    } on Exception {
      state = const SignedOut(AuthFailureReason.server);
    }
  }

  /// Forgets this device's registration and signs out: signing in again
  /// creates new keys. For a device whose private keys are gone.
  Future<void> resetDevice() async {
    final repository = _repository;
    if (repository is RemoteAuthRepository) {
      await repository.forgetDevice();
    }
    await signOut();
  }

  /// Gives up entering the code.
  void cancelPin() => state = const SignedOut();

  /// Throws [AuthFailure] so the form can stay open and explain.
  Future<void> choosePin(String pin) async {
    final current = state;
    if (current is! NeedsNewPin) return;
    final repository = _repository;
    await repository.setPin(pin);
    if (repository is RemoteAuthRepository) {
      await repository.remember(current.account);
    }
    state = SignedIn(current.account);
  }

  Future<UsernameStatus> checkUsername(String username) =>
      _repository.checkUsername(username);

  /// Throws [AuthFailure] so the form can stay open and explain.
  Future<void> createProfile(String username, String displayName) async {
    final account = await _repository.createProfile(username, displayName);
    state = _newAccount ? NeedsNewPin(account) : SignedIn(account);
    _remember(account);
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

  Future<void> setNameColor(int colour) async {
    state = SignedIn(
      await ref.read(accountRepositoryProvider).setNameColor(colour),
    );
  }

  /// The account is gone from the server: this device forgets it too.
  Future<void> accountDeleted() async {
    // Wiping the device would take the other accounts with it.
    final alone =
        _repository is! RemoteAuthRepository || (await accounts()).length <= 1;
    await signOut();
    if (!alone) return;
    if (!ref.read(demoModeProvider)) await wipeDevice();
    await ref.read(lockProvider.notifier).remove();
  }

  SessionStore get _accountStore => ref.read(accountStoreProvider);

  Future<void> _remember(Account account) async {
    if (_repository is! RemoteAuthRepository) return;
    try {
      await rememberAccount(
        _accountStore,
        account.username,
        account.displayName,
      );
    } on Exception {
      // The list is then only missing this one.
    }
  }

  Future<List<DeviceAccount>> accounts() => deviceAccounts(_accountStore);

  /// Changes to another account without signing this one out.
  Future<void> switchTo(int slot) async {
    await useSlot(_accountStore, slot);
    ref.invalidate(authRepositoryProvider);
  }

  /// Opens the sign-in for one more account, keeping the others.
  Future<void> addAccount() async {
    final repository = _repository;
    if (repository is RemoteAuthRepository && repository.google.isSupported) {
      // Otherwise Google would give the same account again.
      await repository.google.signOut();
    }
    await switchTo(await freeSlot(_accountStore));
  }

  /// Signs the active account out; another one still signed in takes over.
  Future<void> signOut() async {
    await _repository.signOut();
    DeviceAccount? next;
    if (_repository is RemoteAuthRepository) {
      next = await forgetActiveAccount(_accountStore);
    }
    if (next != null) {
      await switchTo(next.slot);
    } else {
      state = const SignedOut();
    }
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
