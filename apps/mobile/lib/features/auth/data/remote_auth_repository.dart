import '../../../core/network/api_client.dart';
import 'auth_repository.dart';
import 'google_token_source.dart';
import 'session_store.dart';

const _refreshKey = 'gudvib.refresh';
const _deviceKey = 'gudvib.device';
const _secretKey = 'gudvib.device_secret';

/// Sign-in against the GudVib API.
class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository({
    required this.api,
    required this.google,
    required this.store,
    required this.platform,
  });

  final ApiClient? api;
  final GoogleTokenSource google;
  final SessionStore store;
  final String platform;

  /// Called when the server has ended this session (revoked from another
  /// device, or expired).
  void Function()? onSessionEnded;

  String? _accessToken;
  Future<AuthSession?>? _refreshing;

  /// Kept in memory while the code is asked, so Google is not asked again.
  String? _idToken;

  @override
  bool get isConfigured => api != null && google.isSupported;

  ApiClient get client =>
      api ?? (throw AuthFailure(AuthFailureReason.notConfigured));

  @override
  Future<AuthSession?> restore() => _refresh();

  @override
  Future<AuthSession> signInWithGoogle({
    String? pin,
    bool forgotPin = false,
  }) async {
    final retry = pin != null || forgotPin;
    final idToken = retry && _idToken != null
        ? _idToken!
        : await google.idToken();
    _idToken = idToken;
    final deviceId = await store.read(_deviceKey);
    final secret = await store.read(_secretKey);
    final body = await _guard(
      () => client.postJson(
        'auth/google',
        body: {
          'idToken': idToken,
          'platform': platform,
          'deviceId': ?deviceId,
          'deviceSecret': ?secret,
          'pin': ?pin,
          if (forgotPin) 'forgotPin': true,
        },
      ),
    );
    _idToken = null;
    return _keep(body);
  }

  @override
  Future<void> setPin(String pin, {String? currentPin}) async {
    await authorised(
      (token) => client.putJson(
        'me/pin',
        token: token,
        body: {'pin': pin, 'currentPin': ?currentPin},
      ),
    );
  }

  @override
  Future<UsernameStatus> checkUsername(String username) async {
    final value = Uri.encodeComponent(normalizeUsername(username));
    final body = await authorised(
      (token) => client.getJson('usernames/$value/availability', token: token),
    );
    if (body['available'] == true) return UsernameStatus.available;
    return switch (body['reason']) {
      'taken' => UsernameStatus.taken,
      'reserved' => UsernameStatus.reserved,
      _ => UsernameStatus.invalid,
    };
  }

  @override
  Future<Account> createProfile(String username, String displayName) async {
    final body = await authorised(
      (token) => client.postJson(
        'me/profile',
        token: token,
        body: {'username': username, 'displayName': displayName},
      ),
    );
    return Account.fromJson(body) ??
        (throw AuthFailure(AuthFailureReason.server));
  }

  /// The next sign-in registers this device as a new one.
  Future<void> forgetDevice() async {
    await store.delete(_deviceKey);
    await store.delete(_secretKey);
  }

  @override
  Future<void> signOut() async {
    try {
      await authorised((token) => client.postJson('auth/logout', token: token));
    } on AuthFailure {
      // Offline or already ended: the local session is removed regardless.
    }
    _accessToken = null;
    await store.delete(_refreshKey);
    if (google.isSupported) await google.signOut();
  }

  /// Only one rotation at a time: replaying a refresh token ends the session.
  Future<AuthSession?> _refresh() =>
      _refreshing ??= _rotate().whenComplete(() => _refreshing = null);

  Future<AuthSession?> _rotate() async {
    final token = await store.read(_refreshKey);
    if (token == null) return null;
    try {
      return await _keep(
        await client.postJson('auth/refresh', body: {'refreshToken': token}),
      );
    } on ApiUnreachable {
      throw AuthFailure(AuthFailureReason.offline);
    } on ApiFailure catch (error) {
      if (error.statusCode != 401) {
        throw AuthFailure(AuthFailureReason.server);
      }
      await store.delete(_refreshKey);
      return null;
    }
  }

  Future<AuthSession> _keep(Map<String, Object?> body) async {
    final access = body['accessToken'];
    final refresh = body['refreshToken'];
    final device = body['deviceId'];
    if (access is! String || refresh is! String || device is! String) {
      throw AuthFailure(AuthFailureReason.server);
    }
    _accessToken = access;
    await store.write(_refreshKey, refresh);
    await store.write(_deviceKey, device);
    final secret = body['deviceSecret'];
    if (secret is String) await store.write(_secretKey, secret);
    final profile = body['profile'];
    final suggested = body['suggestedName'];
    return AuthSession(
      account: profile is Map<String, Object?>
          ? Account.fromJson(profile)
          : null,
      suggestedName: suggested is String ? suggested : null,
      needsPin: body['hasPin'] == false,
    );
  }

  /// Runs a call with the access token, renewing it once if it has expired.
  Future<Map<String, Object?>> authorised(
    Future<Map<String, Object?>> Function(String token) call,
  ) => _guard(() async {
    try {
      return await call(_accessToken ?? '');
    } on ApiFailure catch (error) {
      if (error.statusCode != 401) rethrow;
      if (await _refresh() == null) {
        _accessToken = null;
        onSessionEnded?.call();
        rethrow;
      }
      return call(_accessToken ?? '');
    }
  });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ApiUnreachable {
      throw AuthFailure(AuthFailureReason.offline);
    } on ApiFailure catch (error) {
      throw AuthFailure(switch (error.statusCode) {
        _ when error.code == 'pin_required' => AuthFailureReason.pinRequired,
        _ when error.code == 'pin_wrong' => AuthFailureReason.pinWrong,
        _ when error.code == 'pin_locked' => AuthFailureReason.pinLocked,
        _ when error.code == 'pin_reset_pending' =>
          AuthFailureReason.pinResetPending,
        _ when error.code == 'signups_closed' =>
          AuthFailureReason.signupsClosed,
        _ when error.code == 'account_suspended' =>
          AuthFailureReason.accountSuspended,
        _
            when error.code == 'publishing_paused' ||
                error.code == 'channel_creation_closed' =>
          AuthFailureReason.closedByTeam,
        409 => AuthFailureReason.usernameTaken,
        429 => AuthFailureReason.tooManyRequests,
        503 => AuthFailureReason.notConfigured,
        _ => AuthFailureReason.server,
      }, error.statusCode);
    }
  }
}
