import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/data/session_store.dart';
import 'biometrics.dart';

const _key = 'gudvib.lock';
const _attemptsBeforePause = 5;

/// Four digits are few: each new series of wrong tries waits longer.
const _pauses = [
  Duration(seconds: 30),
  Duration(minutes: 5),
  Duration(hours: 1),
];
const pinLength = 4;

/// Minutes away before the code is asked again; 0 is as soon as one leaves.
const lockDelays = [0, 1, 5, 15, 60];
const _defaultDelay = 1;

/// Whether what was left at [left] is still within its [minutes]. A clock put
/// back asks for the code.
bool _within(DateTime? left, int minutes) {
  if (left == null) return false;
  final away = DateTime.now().difference(left);
  return !away.isNegative && away < Duration(minutes: minutes);
}

final lockStoreProvider = Provider<SessionStore>(
  (ref) => const SecureSessionStore(),
);

class LockState {
  const LockState({
    this.hasPin = false,
    this.locked = false,
    this.biometric = false,
    this.delay = _defaultDelay,
  });

  /// One of [lockDelays].
  final int delay;

  /// Fingerprint or face opens as well as the code.
  final bool biometric;

  final bool hasPin;

  /// The whole app is closed until the PIN is typed.
  final bool locked;
}

enum PinResult { ok, wrong, wait }

/// A PIN, or fingerprint or face, that closes the app and chosen conversations. Only a salted, slow
/// hash of it is kept. It guards the screen, not the stored data.
class LockController extends Notifier<LockState> {
  SessionStore get _store => ref.read(lockStoreProvider);

  /// Ends once it is known whether there is a code.
  late Future<void> restored;

  @override
  LockState build() {
    restored = _restore();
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
    final saved = await _read();
    if (saved != null && ref.mounted) {
      final delay = saved['delay'] as int? ?? _defaultDelay;
      final left = DateTime.tryParse('${saved['left']}');
      // The phone may close the app while it is away: the delay still holds.
      final open = _within(left, delay);
      if (open) _left = left;
      state = LockState(
        hasPin: true,
        locked: !open,
        biometric: saved['biometric'] == true,
        delay: delay,
      );
    }
  }

  /// When the app was last left open, while it may still come back unasked.
  DateTime? _left;

  /// The app goes to the background.
  Future<void> leave() async {
    if (!state.hasPin || state.locked) return;
    if (state.delay == 0) return lock();
    // Kept from the first time it was left, until it is seen again.
    _left ??= DateTime.now();
    await _remember(_left);
  }

  /// The app is seen again.
  Future<void> comeBack() async {
    final left = _left;
    if (left == null) return;
    _left = null;
    if (!_within(left, state.delay)) lock();
    await _remember(null);
  }

  Future<void> _remember(DateTime? left) async {
    final saved = await _read();
    if (saved == null) return;
    await _store.write(
      _key,
      jsonEncode({
        ...saved..remove('left'),
        if (left != null) 'left': left.toIso8601String(),
      }),
    );
  }

  Future<void> setDelay(int minutes) async {
    final saved = await _read();
    if (saved == null) return;
    await _store.write(_key, jsonEncode({...saved, 'delay': minutes}));
    state = LockState(
      hasPin: true,
      locked: state.locked,
      biometric: state.biometric,
      delay: minutes,
    );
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
    final biometric = state.hasPin
        ? state.biometric
        : await ref.read(biometricsProvider).available();
    await _store.write(
      _key,
      jsonEncode({
        'salt': base64.encode(salt),
        'hash': await _hash(pin, salt),
        'biometric': biometric,
        'delay': state.delay,
      }),
    );
    state = LockState(hasPin: true, biometric: biometric, delay: state.delay);
  }

  Future<void> setBiometric(bool on) async {
    final saved = await _read();
    if (saved == null) return;
    await _store.write(_key, jsonEncode({...saved, 'biometric': on}));
    state = LockState(
      hasPin: true,
      locked: state.locked,
      biometric: on,
      delay: state.delay,
    );
  }

  /// Wrong tries in a row impose a pause, kept across restarts.
  Future<PinResult> check(String pin) async {
    final saved = await _read();
    if (saved == null) return PinResult.wrong;
    final until = DateTime.tryParse('${saved['until']}');
    if (until != null && until.isAfter(DateTime.now())) return PinResult.wait;
    final salt = base64.decode(saved['salt']! as String);
    final right = await _hash(pin, salt) == saved['hash'];
    final failures = right ? 0 : (saved['failures'] as int? ?? 0) + 1;
    final pauses = right ? 0 : saved['pauses'] as int? ?? 0;
    final pause = failures >= _attemptsBeforePause;
    await _store.write(
      _key,
      jsonEncode({
        'salt': saved['salt'],
        'hash': saved['hash'],
        'biometric': saved['biometric'],
        'delay': ?saved['delay'],
        'failures': pause ? 0 : failures,
        'pauses': pause ? pauses + 1 : pauses,
        if (pause)
          'until': DateTime.now()
              .add(_pauses[min(pauses, _pauses.length - 1)])
              .toIso8601String(),
      }),
    );
    return right ? PinResult.ok : PinResult.wrong;
  }

  Future<PinResult> unlock(String pin) async {
    final result = await check(pin);
    if (result == PinResult.ok) _open();
    return result;
  }

  /// Asks the phone for the fingerprint or face.
  Future<bool> confirmBiometric(String reason) async =>
      state.biometric && await ref.read(biometricsProvider).confirm(reason);

  Future<bool> unlockWithBiometrics(String reason) async {
    final opened = await confirmBiometric(reason);
    if (opened) _open();
    return opened;
  }

  /// Code forgotten: the phone's own lock proves whose it is. Null when the
  /// phone has none. A new code is then chosen; nothing is erased.
  Future<bool?> proveOwner(String reason) async {
    final phone = ref.read(biometricsProvider);
    if (!await phone.hasScreenLock()) return null;
    return phone.confirmOwner(reason);
  }

  void _open() => state = LockState(
    hasPin: true,
    biometric: state.biometric,
    delay: state.delay,
  );

  void lock() {
    if (state.hasPin) {
      state = LockState(
        hasPin: true,
        locked: true,
        biometric: state.biometric,
        delay: state.delay,
      );
    }
  }

  Future<void> remove() async {
    _left = null;
    await _store.delete(_key);
    state = const LockState();
  }
}

final lockProvider = NotifierProvider<LockController, LockState>(
  LockController.new,
);
