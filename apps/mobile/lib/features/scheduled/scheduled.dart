// What is written now and leaves later. It is handed at once to the server,
// which sends it at its hour even if this phone is off. What is private is
// sealed first: the server cannot read it.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

enum ScheduledKind { chat, channel, status, broadcast }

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

/// Most files of one scheduled send.
const maxScheduledFiles = 3;

class ScheduledSend {
  const ScheduledSend({
    required this.id,
    required this.kind,
    required this.target,
    required this.at,
    this.everyDays = 0,
    this.text = '',
    this.options = const {},
    this.files = const [],
    this.handed = false,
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

  /// What describes each attached file, whose bytes are kept apart.
  final List<Map<String, Object?>> files;

  /// The server has it: it leaves without this phone.
  final bool handed;

  /// It could not leave: kept for the person to see and remove.
  final bool failed;

  ScheduledSend copyWith({bool? handed, bool? failed}) => ScheduledSend(
    id: id,
    kind: kind,
    target: target,
    at: at,
    everyDays: everyDays,
    text: text,
    options: options,
    files: files,
    handed: handed ?? this.handed,
    failed: failed ?? this.failed,
  );

  /// The next time it leaves, seen from [now].
  DateTime nextFrom(DateTime now) =>
      everyDays > 0 ? nextTime(at, everyDays, now) : at;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'target': target,
    'at': at.toUtc().toIso8601String(),
    'everyDays': everyDays,
    'text': text,
    'options': options,
    'files': files,
    if (handed) 'handed': true,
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
    files: [
      for (final file in json['files'] as List? ?? const [])
        (file as Map).cast<String, Object?>(),
    ],
    handed: json['handed'] == true,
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

  static String _file(String id, int index) => '$id-$index';

  Future<ScheduledSend> add(
    ScheduledKind kind,
    String target,
    Schedule schedule, {
    String text = '',
    Map<String, Object?> options = const {},
    List<MediaDraft> media = const [],
    Voice? voice,
  }) => _alone(() async {
    final id = newId();
    final described = <Map<String, Object?>>[];
    for (final (index, draft) in media.take(maxScheduledFiles).indexed) {
      await files.write(_file(id, index), draft.bytes);
      final thumb = draft.thumb;
      described.add({
        'mime': draft.mime,
        'width': draft.width,
        'height': draft.height,
        'seconds': ?draft.seconds,
        'name': ?draft.name,
        if (thumb != null) 'thumb': base64Encode(thumb),
      });
    }
    if (voice != null) {
      await files.write(_file(id, 0), Uint8List.fromList(voice.bytes));
      described.add({
        'voice': true,
        'mime': voice.mime,
        'seconds': voice.seconds,
      });
    }
    final item = ScheduledSend(
      id: id,
      kind: kind,
      target: target,
      at: schedule.at,
      everyDays: schedule.everyDays,
      text: text,
      options: options,
      files: described,
    );
    await _save([...await all(), item]);
    return item;
  });

  Future<void> remove(String id) => _alone(() async {
    final items = await all();
    final count = items.where((i) => i.id == id).firstOrNull?.files.length ?? 0;
    await _save([
      for (final item in items)
        if (item.id != id) item,
    ]);
    for (var index = 0; index < count; index++) {
      await files.delete(_file(id, index));
    }
  });

  /// Puts [item] in the place of the one it comes from, if still there.
  Future<void> _replace(ScheduledSend item) => _alone(() async {
    final items = await all();
    final found = items.indexWhere((other) => other.id == item.id);
    // Removed by hand meanwhile: it is not brought back.
    if (found < 0) return;
    items[found] = item;
    await _save(items);
  });

  static var _running = false;

  /// Hands to the server what it does not have yet, and forgets what has left.
  /// False if something still waits for the network.
  Future<({bool done, bool changed})> hand(
    Future<void> Function(ScheduledSend item, List<Uint8List> bytes) send, {
    DateTime? now,
  }) async {
    if (_running) return (done: true, changed: false);
    _running = true;
    var done = true;
    var changed = false;
    try {
      for (final item in await all()) {
        if (item.handed) {
          if (item.everyDays == 0 && item.at.isBefore(now ?? DateTime.now())) {
            await remove(item.id);
            changed = true;
          }
          continue;
        }
        if (item.failed) continue;
        try {
          final bytes = <Uint8List>[];
          for (var index = 0; index < item.files.length; index++) {
            final read = await files.read(_file(item.id, index));
            if (read == null) throw const FormatException('file');
            bytes.add(read);
          }
          await send(item, bytes);
          await _replace(item.copyWith(handed: true));
          for (var index = 0; index < item.files.length; index++) {
            await files.delete(_file(item.id, index));
          }
        } on AuthFailure catch (error) {
          if (error.unreachable) {
            done = false;
          } else {
            await _replace(item.copyWith(failed: true));
          }
        } catch (_) {
          // Refused: nothing is logged, it may concern the message.
          await _replace(item.copyWith(failed: true));
        }
        changed = true;
      }
      return (done: done, changed: changed);
    } finally {
      _running = false;
    }
  }
}

/// The name of where this phone is, so a repeat keeps its hour.
Future<String?> deviceZone() async {
  if (kIsWeb) return null;
  try {
    return await const MethodChannel('gudvib/device')
        .invokeMethod<String>('timeZone');
  } on Exception {
    return null;
  }
}

MediaDraft _draft(Map<String, Object?> file, Uint8List bytes) {
  final thumb = file['thumb'] as String?;
  return MediaDraft(
    bytes: bytes,
    mime: file['mime']! as String,
    width: file['width'] as int? ?? 0,
    height: file['height'] as int? ?? 0,
    seconds: file['seconds'] as int?,
    name: file['name'] as String?,
    thumb: thumb == null ? null : base64Decode(thumb),
  );
}

/// Gives one to the server.
Future<void> handScheduled(
  ScheduledSend item,
  List<Uint8List> bytes, {
  required Messaging messaging,
  required ChannelsRepository? channels,
  required Preferences preferences,
}) async {
  // Already there, the answer having been lost: nothing is sealed twice.
  if (await messaging.holdsScheduled(item.id)) return;
  Voice? voice;
  final media = <MediaDraft>[];
  for (final (index, file) in item.files.indexed) {
    if (file['voice'] == true) {
      voice = Voice(
        bytes[index],
        file['mime']! as String,
        file['seconds']! as int,
      );
    } else {
      media.add(_draft(file, bytes[index]));
    }
  }
  final options = item.options;
  bool on(String key) => options[key] == true;
  int number(String key, int otherwise) => options[key] as int? ?? otherwise;
  final zone = options['zone'] as String?;
  switch (item.kind) {
    case ScheduledKind.chat:
      await messaging.scheduleMessages(
        item.id,
        item.at,
        item.everyDays,
        zone: zone,
        chatIds: [item.target],
        text: item.text,
        media: media,
        voice: voice,
      );
    case ScheduledKind.broadcast:
      final chatIds = <String>[];
      for (final username in (options['members']! as List).cast<String>()) {
        try {
          chatIds.add(await messaging.open(username));
        } on ChatFailure {
          // One person out of reach does not stop the others.
        } on AuthFailure catch (error) {
          if (error.unreachable) rethrow;
        }
      }
      await messaging.scheduleMessages(
        item.id,
        item.at,
        item.everyDays,
        zone: zone,
        chatIds: chatIds,
        text: item.text,
        media: media,
        voice: voice,
      );
    case ScheduledKind.status:
      final group = item.target.isEmpty ? null : item.target;
      await messaging.scheduleStatus(
        item.id,
        item.at,
        item.everyDays,
        zone: zone,
        chatIds: group == null
            ? statusTargetsOf(await messaging.conversations(), preferences)
            : [group],
        days: number('days', 1),
        text: item.text,
        background: number('background', 0),
        font: number('font', 0),
        effect: options['effect'] as String? ?? 'none',
        motion: options['motion'] as String? ?? 'none',
        media: media,
        voice: voice,
        downloadable: on('downloadable'),
      );
    case ScheduledKind.channel:
      if (voice != null) {
        media.add(
          MediaDraft(
            bytes: Uint8List.fromList(voice.bytes),
            mime: voice.mime,
            width: 0,
            height: 0,
            seconds: voice.seconds,
          ),
        );
      }
      final posts = <Map<String, Object?>>[
        for (var i = 0; i < (media.isEmpty ? 1 : media.length); i++)
          {
            'text': i == 0 ? item.text : '',
            if (media.isNotEmpty)
              'media': (await channels!.upload(media[i])).toJson(),
            'signed': on('signed'),
            'commentsEnabled': on('comments'),
          },
      ];
      await messaging.schedulePosts(
        item.id,
        item.at,
        item.everyDays,
        zone: zone,
        channelId: item.target,
        posts: posts,
      );
  }
}

final deviceZoneProvider = FutureProvider<String?>((ref) => deviceZone());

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
