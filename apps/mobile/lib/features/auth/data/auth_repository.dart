/// Why a sign-in or account call failed, in terms the screens can explain.
enum AuthFailureReason {
  cancelled,
  offline,
  notConfigured,
  usernameTaken,
  server,
}

class AuthFailure implements Exception {
  AuthFailure(this.reason);

  final AuthFailureReason reason;
}

class Account {
  const Account({required this.username, required this.displayName});

  final String username;
  final String displayName;
}

/// A signed-in session; [account] is null until a username has been chosen.
class AuthSession {
  const AuthSession({this.account, this.suggestedName});

  final Account? account;
  final String? suggestedName;
}

enum UsernameStatus { available, taken, reserved, invalid }

abstract interface class AuthRepository {
  /// False when this build cannot sign in (no server or no Google client id).
  bool get isConfigured;

  /// Session kept from an earlier launch, or null.
  Future<AuthSession?> restore();

  Future<AuthSession> signInWithGoogle();

  Future<UsernameStatus> checkUsername(String username);

  Future<Account> createProfile(String username, String displayName);

  Future<void> signOut();
}

final _username = RegExp(r'^[a-z][a-z0-9_.]{2,29}$');
final _badPunctuation = RegExp(r'[._]$|[._]{2}');

String normalizeUsername(String value) =>
    value.trim().replaceFirst(RegExp('^@'), '').toLowerCase();

/// Same shape rule as the server, to answer without a round trip.
bool isValidUsername(String normalized) =>
    _username.hasMatch(normalized) && !_badPunctuation.hasMatch(normalized);
