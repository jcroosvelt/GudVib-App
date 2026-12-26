import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/session_store.dart';

const _key = 'gudvib.lock';
const _attemptsBeforePause = 5;
const _pause = Duration(seconds: 30);

final lockStoreProvider = Provider<SessionStore>(
  (ref) => const SecureSessionStore(),
);

class LockState {
  const LockState({this.hasPin = false, this.locked = false});

  final bool hasPin;

  /// The whole app is closed until the PIN is typed.
  final bool locked;
}

enum PinResult { ok, wrong, wait }

/// A PIN that closes the app and chosen conversations. Only a salted, slow
/// hash of it is kept. It guards the screen, not the stored data.
class LockController extends Notifier<LockState> {
  SessionStore get _store => ref.read(lockStoreProvider);

  @override
  LockState build() {
    _restore();
    return const LockState();
  }

  Future<Map<String, Object?>?> _read() async {
    try {
      final raw = await _store.read(_key);
      return raw == null ? null : jsonDecode(raw) as Map<String, Object?>;
    } on Exception {
      return null;
    }
  }

  Future<void> _restore() async {
    if (await _read() != null && ref.mounted) {
      state = const LockState(hasPin: true, locked: true);
    }
  }

  static Future<String> _hash(String pin, List<int> salt) async {
    final key = await Pbkdf2.hmacSha256(
      iterations: 100000,
      bits: 256,
    ).deriveKeyFromPassword(password: pin, nonce: salt);
    return base64.encode(await key.extractBytes());
  }

  Future<void> setPin(String pin) async {
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    await _store.write(
      _key,
      jsonEncode({'salt': base64.encode(salt), 'hash': await _hash(pin, salt)}),
    );
    state = const LockState(hasPin: true);
  }

  /// Five wrong tries in a row impose a pause, kept across restarts.
  Future<PinResult> check(String pin) async {
    final saved = await _read();
    if (saved == null) return PinResult.wrong;
    final until = DateTime.tryParse('${saved['until']}');
    if (until != null && until.isAfter(DateTime.now())) return PinResult.wait;
    final salt = base64.decode(saved['salt']! as String);
    final right = await _hash(pin, salt) == saved['hash'];
    final failures = right ? 0 : (saved['failures'] as int? ?? 0) + 1;
    await _store.write(
      _key,
      jsonEncode({
        'salt': saved['salt'],
        'hash': saved['hash'],
        'failures': failures % _attemptsBeforePause,
        if (failures >= _attemptsBeforePause)
          'until': DateTime.now().add(_pause).toIso8601String(),
      }),
    );
    return right ? PinResult.ok : PinResult.wrong;
  }

  Future<PinResult> unlock(String pin) async {
    final result = await check(pin);
    if (result == PinResult.ok) state = const LockState(hasPin: true);
    return result;
  }

  void lock() {
    if (state.hasPin) state = const LockState(hasPin: true, locked: true);
  }

  Future<void> remove() async {
    await _store.delete(_key);
    state = const LockState();
  }
}

final lockProvider = NotifierProvider<LockController, LockState>(
  LockController.new,
);
