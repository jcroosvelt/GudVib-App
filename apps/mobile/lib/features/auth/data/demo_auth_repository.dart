import '../../../demo/demo_data.dart';
import 'auth_repository.dart';

/// Demo mode: walks through the screens without Google and without a server.
class DemoAuthRepository implements AuthRepository {
  String _name = Demo.myName;

  @override
  bool get isConfigured => true;

  @override
  Future<AuthSession?> restore() async => null;

  @override
  Future<AuthSession> signInWithGoogle({
    String? pin,
    bool forgotPin = false,
  }) async => AuthSession(suggestedName: _name);

  @override
  Future<void> setPin(String pin, {String? currentPin}) async {}

  @override
  Future<UsernameStatus> checkUsername(String username) async {
    final value = normalizeUsername(username);
    if (!isValidUsername(value)) return UsernameStatus.invalid;
    if (value == 'gudvib' || value == 'admin') return UsernameStatus.reserved;
    return value == 'marie' ? UsernameStatus.taken : UsernameStatus.available;
  }

  @override
  Future<Account> createProfile(String username, String displayName) async {
    _name = displayName.trim();
    return Account(username: normalizeUsername(username), displayName: _name);
  }

  @override
  Future<void> signOut() async {}
}
