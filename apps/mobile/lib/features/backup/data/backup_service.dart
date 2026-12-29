import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../demo/demo_mode.dart';
import '../../auth/data/google_token_source.dart';
import '../../auth/data/session_store.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/messaging.dart';
import 'backup_crypto.dart';
import 'drive_backup.dart';

enum BackupProblem {
  /// The key does not open the copy kept in Google Drive.
  wrongKey,

  /// Nothing to restore.
  none,

  /// No conversations on this device yet, or no network.
  unavailable,

  /// Google Drive was not allowed.
  denied,
}

class BackupError implements Exception {
  const BackupError(this.problem);

  final BackupProblem problem;
}

typedef BackupStatus = ({
  /// This device holds a key and keeps the copy up to date.
  bool enabled,

  /// When the copy was last written, null without one.
  DateTime? savedAt,

  /// Google Drive must be allowed (again).
  bool needsAccess,
});

abstract interface class BackupRepository {
  Future<BackupStatus> status();

  /// Starts a new copy under a new key, returned to be written down. It
  /// replaces any copy already there.
  Future<String> enable();

  Future<void> backupNow();

  /// Returns how many messages came back.
  Future<int> restore(String keyText);

  /// Forgets the key and erases the copy.
  Future<void> disable();

  /// The key of this device, to read it again.
  Future<String?> key();

  /// Asks for Google Drive.
  Future<void> allow();
}

/// One opaque block per account.
abstract interface class BackupRemote {
  /// Largest sealed copy this place takes.
  int get maxBytes;

  /// Whether it can be used without asking the person anything.
  Future<bool> ready();

  /// Asks for whatever it needs.
  Future<void> allow();

  Future<({Uint8List? payload, DateTime? at})> read();

  Future<void> write(Uint8List payload);

  Future<void> remove();
}

class Backups implements BackupRepository {
  Backups({
    required this.remote,
    required this.store,
    required this.messaging,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// The person's own Google Drive: GudVib keeps no copy.
  final BackupRemote remote;
  final SessionStore store;
  final Messaging messaging;
  final DateTime Function() _now;

  String get _account => messaging.userId;
  String get _keyName => 'gudvib.backup.key.$_account';
  String get _lastName => 'gudvib.backup.last.$_account';

  Future<Uint8List?> _key() async {
    final text = await store.read(_keyName);
    return text == null ? null : parseBackupKey(text);
  }

  @override
  Future<String?> key() => store.read(_keyName);

  @override
  Future<BackupStatus> status() async {
    final ready = await remote.ready();
    return (
      enabled: await _key() != null,
      savedAt: ready ? (await remote.read()).at : null,
      needsAccess: !ready,
    );
  }

  @override
  Future<void> allow() => remote.allow();

  @override
  Future<String> enable() async {
    final key = newBackupKey();
    await _upload(key);
    final text = formatBackupKey(key);
    await store.write(_keyName, text);
    return text;
  }

  Future<void> _upload(Uint8List key) async {
    final history = await messaging.exportHistory();
    var sealed = await sealBackup(history, key, _account);
    // Too large: the oldest half of each conversation is left out, again and
    // again until it fits.
    while (sealed.length > remote.maxBytes) {
      var cut = false;
      for (final chat in history) {
        final messages = chat['messages']! as List;
        if (messages.isEmpty) continue;
        messages.removeRange(0, (messages.length + 1) ~/ 2);
        cut = true;
      }
      if (!cut) throw const BackupError(BackupProblem.unavailable);
      sealed = await sealBackup(history, key, _account);
    }
    await remote.write(sealed);
    await store.write(_lastName, _now().toUtc().toIso8601String());
  }

  @override
  Future<void> backupNow() async {
    final key = await _key();
    if (key == null) return;
    final there = (await remote.read()).payload;
    // Another device started a new copy under another key: leave it alone.
    if (there != null && await openBackup(there, key, _account) == null) {
      throw const BackupError(BackupProblem.wrongKey);
    }
    await _upload(key);
  }

  /// Once a day, when the backup is on.
  Future<void> backupIfDue() async {
    // Never asks for anything by itself.
    if (await _key() == null || !await remote.ready()) return;
    final last = DateTime.tryParse(await store.read(_lastName) ?? '');
    if (last != null && _now().difference(last) < const Duration(days: 1)) {
      return;
    }
    await backupNow();
  }

  @override
  Future<int> restore(String keyText) async {
    final key = parseBackupKey(keyText);
    if (key == null) throw const BackupError(BackupProblem.wrongKey);
    final there = (await remote.read()).payload;
    if (there == null) throw const BackupError(BackupProblem.none);
    final history = await openBackup(there, key, _account);
    if (history == null) throw const BackupError(BackupProblem.wrongKey);
    final added = await messaging.importHistory(history);
    await store.write(_keyName, formatBackupKey(key));
    return added;
  }

  @override
  Future<void> disable() async {
    await remote.remove();
    await store.delete(_keyName);
    await store.delete(_lastName);
  }
}

/// Demo mode: nothing leaves the device and nothing is kept.
class DemoBackups implements BackupRepository {
  String? _key;
  DateTime? _at;

  @override
  Future<BackupStatus> status() async =>
      (enabled: _key != null, savedAt: _at, needsAccess: false);

  @override
  Future<void> allow() async {}

  @override
  Future<String> enable() async {
    _at = DateTime.now();
    return _key = formatBackupKey(newBackupKey());
  }

  @override
  Future<void> backupNow() async => _at = DateTime.now();

  @override
  Future<int> restore(String keyText) async {
    if (parseBackupKey(keyText) == null) {
      throw const BackupError(BackupProblem.wrongKey);
    }
    throw const BackupError(BackupProblem.none);
  }

  @override
  Future<void> disable() async => _key = _at = null;

  @override
  Future<String?> key() async => _key;
}

/// Google Drive is offered on Android builds set up for Google.
bool get driveOffered =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android &&
    googleServerClientId.isNotEmpty;

Backups backupsFor(Messaging messaging, SessionStore store) => Backups(
  remote: DriveBackupRemote(GoogleDriveAccess(), messaging.userId),
  store: store,
  messaging: messaging,
);

/// Whether a backup can be kept on this device.
final driveOfferedProvider = Provider<bool>(
  (ref) => ref.watch(demoModeProvider) || driveOffered,
);

/// Null until the conversations of this device are ready, and where there is
/// no Google Drive.
final backupProvider = Provider<BackupRepository?>((ref) {
  if (ref.watch(demoModeProvider)) return DemoBackups();
  final messaging = ref.watch(chatsProvider.select((s) => s.messaging));
  if (messaging == null || !driveOffered) return null;
  return backupsFor(messaging, const SecureSessionStore());
});
