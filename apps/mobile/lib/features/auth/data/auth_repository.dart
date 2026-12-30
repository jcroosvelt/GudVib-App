/// Why a sign-in or account call failed, in terms the screens can explain.
enum AuthFailureReason {
  cancelled,
  offline,
  notConfigured,
  usernameTaken,
  tooManyRequests,
  pinRequired,
  pinWrong,
  pinLocked,
  pinResetPending,
  server,
}

class AuthFailure implements Exception {
  AuthFailure(this.reason, [this.status]);

  final AuthFailureReason reason;

  /// HTTP status of the refusal, when the server answered.
  final int? status;

  /// No network, or a server that is down: worth trying again as it is.
  bool get unreachable =>
      reason == AuthFailureReason.offline || (status ?? 0) >= 500;
}

class Account {
  const Account({
    required this.username,
    required this.displayName,
    this.bio,
    this.nameColor = 0,
  });

  static Account? fromJson(Map<String, Object?> json) {
    final username = json['username'];
    final name = json['displayName'];
    final bio = json['bio'];
    final colour = json['nameColor'];
    return username is String && name is String
        ? Account(
            username: username,
            displayName: name,
            bio: bio is String ? bio : null,
            nameColor: colour is int ? colour : 0,
          )
        : null;
  }

  final String username;
  final String displayName;
  final String? bio;

  /// The colour of the name in groups.
  final int nameColor;
}

/// A signed-in session; [account] is null until a username has been chosen.
class AuthSession {
  const AuthSession({this.account, this.suggestedName, this.needsPin = false});

  /// The account has not chosen its two-factor code yet.
  final bool needsPin;

  final Account? account;
  final String? suggestedName;
}

enum UsernameStatus { available, taken, reserved, invalid }

abstract interface class AuthRepository {
  /// False when this build cannot sign in (no server or no Google client id).
  bool get isConfigured;

  /// Session kept from an earlier launch, or null.
  Future<AuthSession?> restore();

  /// On a new installation the account's code is asked: [pin] answers, and
  /// [forgotPin] asks for its delayed removal.
  Future<AuthSession> signInWithGoogle({String? pin, bool forgotPin = false});

  /// Chooses the two-factor code; changing it needs [currentPin].
  Future<void> setPin(String pin, {String? currentPin});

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

/// For a provider: asks again while the server cannot be reached, so that what
/// a slow start missed appears by itself.
Duration? retryWhileUnreachable(int count, Object error) =>
    error is AuthFailure && error.unreachable
    ? Duration(seconds: count < 4 ? 2 << count : 30)
    : null;
