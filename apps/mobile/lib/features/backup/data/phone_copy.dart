// The copy kept among the phone's own files, in a folder the application makes
// itself (Documents/GudVib; before Android 10, one the person chooses). It stays when the application is removed; a new phone, or a phone
// reset, does not have it. Sealed with a key the server gives back to whoever
// signs in to this account; the server never has the copy.
import 'dart:convert';

import 'package:archive/archive.dart' show GZipDecoder, GZipEncoder;
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../demo/demo_mode.dart';
import '../../auth/data/session_store.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/messaging.dart';

/// The folder of the phone holding the copy.
abstract interface class CopyFolder {
  /// Its name, or null when the person has to choose one.
  Future<String?> name();

  /// Whether an earlier installation left a copy that only the person can open
  /// again, by confirming the folder.
  Future<bool> hasOld();

  /// Asks the person for one; null when they gave up.
  Future<String?> pick();

  Future<List<String>> list();

  /// Null when there is no such file. Throws when the key does not open it.
  Future<Uint8List?> read(String name, Uint8List key, String about);

  Future<void> write(String name, Uint8List bytes, Uint8List key, String about);

  Future<void> delete(String name);
}

/// Android's folder picker; the sealing is done there, fast enough for videos.
class PhoneFolder implements CopyFolder {
  const PhoneFolder();

  static const _channel = MethodChannel('gudvib/vault');

  @override
  Future<String?> name() => _channel.invokeMethod<String>('folder');

  @override
  Future<bool> hasOld() async =>
      await _channel.invokeMethod<bool>('hasOld') ?? false;

  @override
  Future<String?> pick() => _channel.invokeMethod<String>('pick');

  @override
  Future<List<String>> list() async =>
      await _channel.invokeListMethod<String>('list') ?? const [];

  @override
  Future<Uint8List?> read(String name, Uint8List key, String about) =>
      _channel.invokeMethod<Uint8List>('read', {
        'name': name,
        'key': key,
        'about': about,
      });

  @override
  Future<void> write(
    String name,
    Uint8List bytes,
    Uint8List key,
    String about,
  ) => _channel.invokeMethod<void>('write', {
    'name': name,
    'bytes': bytes,
    'key': key,
    'about': about,
  });

  @override
  Future<void> delete(String name) =>
      _channel.invokeMethod<void>('delete', {'name': name});
}

/// Larger than this, a file is left out: it would not fit in memory.
const largestCopied = 150 * 1024 * 1024;

typedef CopyStatus = ({
  /// The chosen folder, null without one.
  String? folder,
  DateTime? savedAt,
});

class PhoneCopy {
  PhoneCopy({
    required this.folder,
    required this.messaging,
    required this.store,
    required this._askKey,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final CopyFolder folder;
  final Messaging messaging;
  final SessionStore store;
  final Future<Uint8List> Function() _askKey;
  final DateTime Function() _now;

  /// One copy at a time.
  static Future<void> _busy = Future.value();

  String get _account => messaging.userId;
  String get _keyName => 'gudvib.copy.key.$_account';
  String get _lastName => 'gudvib.copy.last.$_account';

  /// Set once what the folder held was brought back: before that, writing
  /// would replace it with less.
  String get _readyName => 'gudvib.copy.ready.$_account';

  /// Several accounts may share a folder.
  Future<String> _prefix() async {
    final hash = await Sha256().hash(utf8.encode(_account));
    return [
      for (final b in hash.bytes.take(8)) b.toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  Future<String> _fileOf(String prefix, String id) async {
    final hash = await Sha256().hash(utf8.encode(id));
    return '$prefix-${[for (final b in hash.bytes.take(16)) b.toRadixString(16).padLeft(2, '0')].join()}.gudvib';
  }

  String _about(String name) => 'gudvib-copy-v1:$_account:$name';

  Future<Uint8List> _key() async {
    final kept = await store.read(_keyName);
    if (kept != null) return base64.decode(kept);
    final key = await _askKey();
    await store.write(_keyName, base64.encode(key));
    return key;
  }

  Future<CopyStatus> status() async {
    final name = await folder.name();
    final ready = await store.read(_readyName) == name;
    return (
      folder: ready ? name : null,
      savedAt: DateTime.tryParse(await store.read(_lastName) ?? ''),
    );
  }

  /// Starts using the folder the application made, when there is nothing to
  /// bring back from it. False when the person has to do something first.
  /// With [beside], an old copy was left aside: a new one is written next to
  /// it, without touching it.
  Future<bool> adopt({bool beside = false}) async {
    final name = await folder.name();
    if (name == null || (!beside && await folder.hasOld())) return false;
    await store.write(_readyName, name);
    await save();
    return true;
  }

  /// Chooses the folder, brings back what it holds, then writes. Returns how
  /// many messages came back, or null when the person gave up.
  Future<int?> choose() async {
    final name = await folder.pick();
    if (name == null) return null;
    final key = await _key();
    final prefix = await _prefix();
    final messages = '$prefix-messages.gudvib';
    var added = 0;
    final packed = await folder.read(messages, key, _about(messages));
    if (packed != null) {
      final history = jsonDecode(
        utf8.decode(const GZipDecoder().decodeBytes(packed)),
      );
      added = await messaging.importHistory(history as List<Object?>);
      final there = (await folder.list()).toSet();
      for (final file in await messaging.keptFiles()) {
        final name = await _fileOf(prefix, file.id);
        if (!there.contains(name)) continue;
        try {
          final found = await folder.read(name, key, _about(name));
          if (found == null) continue;
          final end = found.indexOf(0);
          await messaging.putBack(
            file,
            utf8.decode(found.sublist(0, end)),
            found.sublist(end + 1),
          );
        } on Exception {
          // A damaged file does not stop the others.
          continue;
        }
      }
    }
    await store.write(_readyName, name);
    await save();
    return added;
  }

  /// Writes the conversations, and the files not yet there.
  Future<void> save() =>
      _busy = _busy.then((_) => _save(), onError: (_) => _save());

  Future<void> _save() async {
    final name = await folder.name();
    if (name == null || await store.read(_readyName) != name) return;
    final key = await _key();
    final prefix = await _prefix();
    final history = await messaging.exportHistory();
    final messages = '$prefix-messages.gudvib';
    await folder.write(
      messages,
      Uint8List.fromList(
        const GZipEncoder().encodeBytes(utf8.encode(jsonEncode(history))),
      ),
      key,
      _about(messages),
    );
    final there = (await folder.list()).toSet();
    final wanted = <String>{messages};
    for (final file in await messaging.keptFiles()) {
      final name = await _fileOf(prefix, file.id);
      wanted.add(name);
      if (there.contains(name)) continue;
      try {
        final found = await messaging.localFile(file);
        if (found == null || found.bytes.length > largestCopied) continue;
        await folder.write(
          name,
          Uint8List.fromList([...utf8.encode(found.mime), 0, ...found.bytes]),
          key,
          _about(name),
        );
      } on Exception {
        // Another time.
        continue;
      }
    }
    // What was deleted, or disappeared, leaves the copy too.
    for (final old in there) {
      if (old.startsWith('$prefix-') && !wanted.contains(old)) {
        await folder.delete(old);
      }
    }
    await store.write(_lastName, _now().toUtc().toIso8601String());
  }
}

PhoneCopy phoneCopyFor(Messaging messaging, {CopyFolder? folder}) => PhoneCopy(
  folder: folder ?? const PhoneFolder(),
  messaging: messaging,
  store: messaging.store,
  askKey: () async {
    final answer = await messaging.session.authorised(
      (token) =>
          messaging.session.client.getJson('me/backup/local-key', token: token),
    );
    return base64.decode(answer['key']! as String);
  },
);

/// Android only: a browser has no folders, and iOS no such choice.
final phoneCopyOfferedProvider = Provider<bool>(
  (ref) =>
      !ref.watch(demoModeProvider) &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android,
);

final copyFolderProvider = Provider<CopyFolder>((ref) => const PhoneFolder());

/// Null until the conversations of this device are ready.
final phoneCopyProvider = Provider<PhoneCopy?>((ref) {
  if (!ref.watch(phoneCopyOfferedProvider)) return null;
  final messaging = ref.watch(chatsProvider.select((s) => s.messaging));
  if (messaging == null) return null;
  return phoneCopyFor(messaging, folder: ref.watch(copyFolderProvider));
});
