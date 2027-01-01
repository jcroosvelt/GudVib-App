import 'dart:async';
import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../../../core/storage/blob_store.dart';
import 'auth_repository.dart';
import 'google_token_source.dart';
import 'session_store.dart';

const _refreshKey = 'gudvib.refresh';
const _deviceKey = 'gudvib.device';
const _secretKey = 'gudvib.device_secret';
const _profileKey = 'gudvib.profile';

/// The registration this phone has for each Google account seen on it, kept
/// through sign-outs: what was sent meanwhile is encrypted for that one.
const _knownKey = 'gudvib.devices';

/// Which Google account a token is for. Only read to find this phone's own
/// records: the server is the one that checks the token.
String? _subject(String idToken) {
  final parts = idToken.split('.');
  if (parts.length != 3) return null;
  try {
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    return claims is Map && claims['sub'] is String
        ? claims['sub'] as String
        : null;
  } on FormatException {
    return null;
  }
}

/// Sign-in against the GudVib API.
class RemoteAuthRepository implements AuthRepository {
  RemoteAuthRepository({
    required this.api,
    required this.google,
    required this.store,
    required this.platform,
    this.cache,
  });

  /// Where the last answers are kept, to show them without a network.
  final BlobStore? cache;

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

  /// The account kept on the device opens the application at once, network or
  /// not. The server is then asked behind: only it can end a session.
  @override
  Future<AuthSession?> restore() async {
    final kept = await _keptAccount();
    if (kept == null || await store.read(_refreshKey) == null) {
      return _refresh();
    }
    unawaited(_confirm());
    return AuthSession(account: kept);
  }

  Future<void> _confirm() async {
    try {
      if (await _refresh() == null) onSessionEnded?.call();
    } on Exception {
      // No network or no server: the next call asks again.
    }
  }

  Future<Account?> _keptAccount() async {
    final raw = await store.read(_profileKey);
    if (raw == null) return null;
    final saved = jsonDecode(raw);
    return saved is Map<String, Object?> ? Account.fromJson(saved) : null;
  }

  /// Notes who is signed in, for the next start without a network.
  Future<void> remember(Account account) => store.write(
    _profileKey,
    jsonEncode({
      'username': account.username,
      'displayName': account.displayName,
      'bio': account.bio,
      'nameColor': account.nameColor,
    }),
  );

  /// True if an account is signed in here. Nothing is asked of the server.
  Future<bool> get hasSession async =>
      await store.read(_refreshKey) != null &&
      await store.read(_profileKey) != null;

  /// The device this account is registered as.
  Future<String?> deviceId() => store.read(_deviceKey);

  /// What [cached] kept under [name], without asking the server.
  Future<Map<String, Object?>?> peek(String name) async {
    final kept = cache;
    if (kept == null) return null;
    try {
      final saved = await kept.get('gudvib.cache.${await deviceId()}.$name');
      if (saved == null) return null;
      return jsonDecode(utf8.decode(saved)) as Map<String, Object?>;
    } catch (_) {
      return null;
    }
  }

  /// A call whose answer is kept on the device and given back while the server
  /// cannot be reached.
  Future<Map<String, Object?>> cached(
    String name,
    Future<Map<String, Object?>> Function(String token) call,
  ) async {
    final kept = cache;
    if (kept == null) return authorised(call);
    final key = 'gudvib.cache.${await deviceId()}.$name';
    try {
      final answer = await authorised(call);
      try {
        await kept.put(key, utf8.encode(jsonEncode(answer)));
      } on Exception {
        // Only missing the next time there is no network.
      }
      return answer;
    } on AuthFailure catch (error) {
      if (!error.unreachable) rethrow;
      final saved = await kept.get(key);
      if (saved == null) rethrow;
      return jsonDecode(utf8.decode(saved)) as Map<String, Object?>;
    }
  }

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
    final subject = _subject(idToken);
    final mine = (await _known())[subject];
    final deviceId = mine?['id'] as String? ?? await store.read(_deviceKey);
    final secret = mine?['secret'] as String? ?? await store.read(_secretKey);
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
    final opened = await _keep(body);
    if (subject != null) await _noteDevice(subject);
    return opened;
  }

  Future<Map<String, Map<String, Object?>>> _known() async {
    final raw = await store.read(_knownKey);
    if (raw == null) return {};
    return {
      for (final entry in (jsonDecode(raw) as Map<String, Object?>).entries)
        entry.key: entry.value! as Map<String, Object?>,
    };
  }

  Future<void> _noteDevice(String subject) async {
    final id = await store.read(_deviceKey);
    final secret = await store.read(_secretKey);
    if (id == null || secret == null) return;
    await store.write(
      _knownKey,
      jsonEncode({
        ...await _known(),
        subject: {'id': id, 'secret': secret},
      }),
    );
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
    final gone = await store.read(_deviceKey);
    final known = await _known();
    known.removeWhere((_, device) => device['id'] == gone);
    await store.write(_knownKey, jsonEncode(known));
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
    await store.delete(_profileKey);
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
        await client.postJson(
          'auth/refresh',
          body: {'refreshToken': token},
          // A slow answer given up on is an answer lost.
          timeout: const Duration(seconds: 30),
        ),
      );
    } on ApiUnreachable {
      throw AuthFailure(AuthFailureReason.offline);
    } on ApiFailure catch (error) {
      if (error.statusCode != 401) {
        throw AuthFailure(AuthFailureReason.server);
      }
      await store.delete(_refreshKey);
      await store.delete(_profileKey);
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
    final account = profile is Map<String, Object?>
        ? Account.fromJson(profile)
        : null;
    // An account that must still choose its code is not opened from here.
    if (body['hasPin'] == false) {
      await store.delete(_profileKey);
    } else if (account != null) {
      await remember(account);
    }
    return AuthSession(
      account: account,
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
        409 => AuthFailureReason.usernameTaken,
        429 => AuthFailureReason.tooManyRequests,
        503 => AuthFailureReason.notConfigured,
        _ => AuthFailureReason.server,
      }, error.statusCode);
    }
  }
}
