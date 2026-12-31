// What is written now and leaves later. It stays on this phone, which sends it
// when its hour comes: the server never holds it, so private messages are
// encrypted only as they leave, like any other.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/session_store.dart';
import '../channels/channels_repository.dart';
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../chats/data/messaging.dart';
import '../media/data/media_models.dart';
import '../settings/preferences.dart';
import 'scheduled_files.dart';

/// Once, every day, every 3 days or every week.
const scheduleRepeats = [0, 1, 3, 7];

/// When, and how often again (0: once).
typedef Schedule = ({DateTime at, int everyDays});

enum ScheduledKind { chat, channel, status }

/// The first time after [now] a repeating send comes back. The hour of the
/// clock is kept, even across a change of time.
DateTime nextTime(DateTime at, int everyDays, DateTime now) {
  var next = at;
  while (!next.isAfter(now)) {
    next = DateTime(
      next.year,
      next.month,
      next.day + everyDays,
      at.hour,
      at.minute,
    );
  }
  return next;
}

class ScheduledSend {
  const ScheduledSend({
    required this.id,
    required this.kind,
    required this.target,
    required this.at,
    this.everyDays = 0,
    this.text = '',
    this.options = const {},
    this.file,
    this.failed = false,
  });

  final String id;
  final ScheduledKind kind;

  /// The conversation or channel; for a status, its group, or empty.
  final String target;
  final DateTime at;
  final int everyDays;
  final String text;

  /// How it is shown: the look of a status, what a publication allows.
  final Map<String, Object?> options;

  /// What describes the attached file, whose bytes are kept apart.
  final Map<String, Object?>? file;

  /// It could not leave: kept for the person to see and remove.
  final bool failed;

  ScheduledSend copyWith({DateTime? at, bool? failed}) => ScheduledSend(
    id: id,
    kind: kind,
    target: target,
    at: at ?? this.at,
    everyDays: everyDays,
    text: text,
    options: options,
    file: file,
    failed: failed ?? this.failed,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'target': target,
    'at': at.toUtc().toIso8601String(),
    'everyDays': everyDays,
    'text': text,
    'options': options,
    'file': ?file,
    if (failed) 'failed': true,
  };

  static ScheduledSend fromJson(Map<String, Object?> json) => ScheduledSend(
    id: json['id']! as String,
    kind: ScheduledKind.values.byName(json['kind']! as String),
    target: json['target']! as String,
    at: DateTime.parse(json['at']! as String).toLocal(),
    everyDays: json['everyDays'] as int? ?? 0,
    text: json['text'] as String? ?? '',
    options: (json['options'] as Map?)?.cast<String, Object?>() ?? const {},
    file: (json['file'] as Map?)?.cast<String, Object?>(),
    failed: json['failed'] == true,
  );
}

/// What one account has waiting.
class ScheduledStore {
  ScheduledStore(this.store, this.files, String account)
    : _key = 'gudvib.scheduled.$account';

  final SessionStore store;
  final ScheduledFiles files;
  final String _key;

  /// One change of the list at a time.
  static Future<void> _last = Future.value();

  Future<T> _alone<T>(Future<T> Function() change) {
    final result = _last.then((_) => change());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<List<ScheduledSend>> all() async {
    final raw = await store.read(_key);
    if (raw == null) return [];
    return [
      for (final item in jsonDecode(raw) as List)
        ScheduledSend.fromJson((item as Map).cast<String, Object?>()),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<void> _save(List<ScheduledSend> items) =>
      store.write(_key, jsonEncode([for (final item in items) item.toJson()]));

  Future<ScheduledSend> add(
    ScheduledKind kind,
    String target,
    Schedule schedule, {
    String text = '',
    Map<String, Object?> options = const {},
    MediaDraft? media,
    Voice? voice,
  }) => _alone(() async {
    final id =
        '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
    Map<String, Object?>? file;
    if (media != null) {
      await files.write(id, media.bytes);
      final thumb = media.thumb;
      file = {
        'mime': media.mime,
        'width': media.width,
        'height': media.height,
        'seconds': ?media.seconds,
        'name': ?media.name,
        if (thumb != null) 'thumb': base64Encode(thumb),
      };
    } else if (voice != null) {
      await files.write(id, Uint8List.fromList(voice.bytes));
      file = {'voice': true, 'mime': voice.mime, 'seconds': voice.seconds};
    }
    final item = ScheduledSend(
      id: id,
      kind: kind,
      target: target,
      at: schedule.at,
      everyDays: schedule.everyDays,
      text: text,
      options: options,
      file: file,
    );
    await _save([...await all(), item]);
    return item;
  });

  Future<void> remove(String id) => _alone(() async {
    await _save([
      for (final item in await all())
        if (item.id != id) item,
    ]);
    await files.delete(id);
  });

  /// Puts [item] in the place of the one it comes from, or takes it out.
  Future<bool> _replace(String id, ScheduledSend? item) => _alone(() async {
    final items = await all();
    final found = items.indexWhere((other) => other.id == id);
    if (found < 0 && item == null) return false;
    if (found >= 0) items.removeAt(found);
    // Removed by hand meanwhile: it is not brought back.
    await _save([...items, ?item]);
    return found >= 0;
  });

  static var _running = false;

  /// Sends what is due. Each is taken off (or moved to its next time) before
  /// it leaves, so that it never leaves twice; without a network it comes
  /// back. False if something due remains. Also returns what comes next.
  Future<({bool done, int sent, List<ScheduledSend> waiting})> run(
    DateTime now, {
    required Future<void> Function(ScheduledSend item, Uint8List? bytes) send,
    required bool premium,
  }) async {
    var done = true;
    var sent = 0;
    if (_running) {
      return (done: true, sent: 0, waiting: const <ScheduledSend>[]);
    }
    _running = true;
    try {
      for (final item in await all()) {
        if (item.failed || item.at.isAfter(now)) continue;
        final repeats = item.everyDays > 0;
        if (repeats && !premium) {
          await _replace(item.id, item.copyWith(failed: true));
          continue;
        }
        final next = repeats
            ? item.copyWith(at: nextTime(item.at, item.everyDays, now))
            : null;
        if (!await _replace(item.id, next)) continue;
        try {
          final bytes = item.file == null ? null : await files.read(item.id);
          if (item.file != null && bytes == null) {
            await _replace(item.id, item.copyWith(failed: true));
            continue;
          }
          await send(item, bytes);
          sent++;
          if (!repeats) await files.delete(item.id);
        } on AuthFailure catch (error) {
          done = !error.unreachable && done;
          await _replace(item.id, item.copyWith(failed: !error.unreachable));
        } catch (_) {
          // Refused: nothing is logged, it may concern the message.
          await _replace(item.id, item.copyWith(failed: true));
        }
      }
      return (done: done, sent: sent, waiting: await all());
    } finally {
      _running = false;
    }
  }
}

/// Sends one, as if its button had just been touched.
Future<void> sendScheduled(
  ScheduledSend item,
  Uint8List? bytes, {
  required Messaging messaging,
  required ChannelsRepository? channels,
  required Preferences preferences,
}) async {
  final file = item.file;
  Voice? voice;
  MediaDraft? media;
  if (file != null && bytes != null) {
    if (file['voice'] == true) {
      voice = Voice(bytes, file['mime']! as String, file['seconds']! as int);
    } else {
      final thumb = file['thumb'] as String?;
      media = MediaDraft(
        bytes: bytes,
        mime: file['mime']! as String,
        width: file['width']! as int,
        height: file['height']! as int,
        seconds: file['seconds'] as int?,
        name: file['name'] as String?,
        thumb: thumb == null ? null : base64Decode(thumb),
      );
    }
  }
  final options = item.options;
  bool on(String key) => options[key] == true;
  int number(String key, int otherwise) => options[key] as int? ?? otherwise;
  switch (item.kind) {
    case ScheduledKind.chat:
      if (voice != null) {
        await messaging.sendVoice(item.target, voice);
      } else if (media != null) {
        await messaging.sendMedia(item.target, media, caption: item.text);
      } else {
        await messaging.send(item.target, item.text);
      }
    case ScheduledKind.channel:
      final draft = voice != null
          ? MediaDraft(
              bytes: Uint8List.fromList(voice.bytes),
              mime: voice.mime,
              width: 0,
              height: 0,
              seconds: voice.seconds,
            )
          : media;
      await channels!.publish(
        item.target,
        item.text,
        signed: on('signed'),
        comments: on('comments'),
        media: draft == null ? null : await channels.upload(draft),
      );
    case ScheduledKind.status:
      final group = item.target.isEmpty ? null : item.target;
      await messaging.publishStatus(
        days: number('days', 1),
        text: item.text,
        background: number('background', 0),
        font: number('font', 0),
        effect: options['effect'] as String? ?? 'none',
        motion: options['motion'] as String? ?? 'none',
        media: media,
        voice: voice,
        downloadable: on('downloadable'),
        group: group,
        chatIds: group == null
            ? statusTargetsOf(await messaging.conversations(), preferences)
            : const [],
      );
  }
}

/// What the signed-in account has waiting, null before its keys are ready.
final scheduledStoreProvider = Provider<ScheduledStore?>((ref) {
  final messaging = ref.watch(chatsProvider.select((c) => c.messaging));
  if (messaging == null) return null;
  return ScheduledStore(
    ref.watch(accountStoreProvider),
    ref.watch(scheduledFilesProvider),
    messaging.userId,
  );
});

final scheduledProvider = FutureProvider<List<ScheduledSend>>(
  (ref) async => await ref.watch(scheduledStoreProvider)?.all() ?? const [],
);
