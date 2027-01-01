// What leaves the keyboard at once: messages and publications wait here, on
// the phone, until the network takes them.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/blob_store.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/session_store.dart';
import '../channels/channels_repository.dart';
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../chats/data/messaging.dart';
import '../media/data/media_models.dart';
import '../browser/link_preview.dart';
import '../settings/preferences.dart';

enum JobKind { chat, channel }

class Job {
  Job({
    required this.kind,
    required this.target,
    this.text = '',
    this.replyTo,
    this.voice,
    this.media,
    this.signed = false,
    this.comments = false,
    this.statusDays,
    this.style,
    String? id,
    DateTime? at,
  }) : id = id ?? newId(),
       at = at ?? DateTime.now();

  final String id;
  final JobKind kind;

  /// The conversation or the channel.
  final String target;
  final String text;
  final String? replyTo;
  final Voice? voice;
  final MediaDraft? media;
  final bool signed;
  final bool comments;
  final int? statusDays;
  final OfficialStyle? style;
  final DateTime at;

  /// The file of a publication, once the server holds it.
  MediaRef? uploaded;

  /// Refused: it stays until the person decides.
  bool failed = false;

  /// Left: kept a moment, until the screen shows it.
  bool done = false;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'target': target,
    'text': text,
    'replyTo': ?replyTo,
    'at': at.toIso8601String(),
    'signed': signed,
    'comments': comments,
    'statusDays': ?statusDays,
    if (style case final s?)
      'style': [s.background, s.font, s.effect, s.motion],
    if (voice case final v?) 'voice': {'mime': v.mime, 'seconds': v.seconds},
    if (media case final m?)
      'media': {
        'mime': m.mime,
        'width': m.width,
        'height': m.height,
        'seconds': ?m.seconds,
        'name': ?m.name,
        'album': ?m.album,
        if (m.thumb case final thumb?) 'thumb': base64.encode(thumb),
      },
    'uploaded': ?uploaded?.toJson(),
    'failed': failed,
  };

  static Job fromJson(Map<String, Object?> json, Uint8List? bytes) {
    final voice = json['voice'] as Map<String, Object?>?;
    final media = json['media'] as Map<String, Object?>?;
    final style = json['style'] as List?;
    final thumb = media?['thumb'] as String?;
    return Job(
        id: json['id']! as String,
        at: DateTime.parse(json['at']! as String),
        kind: JobKind.values.byName(json['kind']! as String),
        target: json['target']! as String,
        text: json['text']! as String,
        replyTo: json['replyTo'] as String?,
        signed: json['signed'] == true,
        comments: json['comments'] == true,
        statusDays: json['statusDays'] as int?,
        style: style == null
            ? null
            : (
                background: style[0] as int,
                font: style[1] as int,
                effect: style[2] as String,
                motion: style[3] as String,
              ),
        voice: voice == null
            ? null
            : Voice(bytes!, voice['mime']! as String, voice['seconds']! as int),
        media: media == null
            ? null
            : MediaDraft(
                bytes: bytes!,
                mime: media['mime']! as String,
                width: media['width']! as int,
                height: media['height']! as int,
                seconds: media['seconds'] as int?,
                name: media['name'] as String?,
                album: media['album'] as String?,
                thumb: thumb == null ? null : base64.decode(thumb),
              ),
      )
      ..uploaded = MediaRef.fromJson(json['uploaded'])
      ..failed = json['failed'] == true;
  }

  Uint8List? get bytes =>
      media?.bytes ?? (voice == null ? null : Uint8List.fromList(voice!.bytes));
}

/// Where what waits is kept. Null keeps it in memory only.
final outboxStoreProvider = Provider<BlobStore?>(
  (ref) => deviceBlobs(const SecureSessionStore()),
);

/// How long before what could not leave is tried again.
const outboxRetry = Duration(seconds: 10);

class Outbox extends Notifier<List<Job>> {
  /// One after the other for each conversation or channel.
  final _turns = <String, Future<void>>{};
  final _running = <String>{};
  Timer? _again;
  final _leaving = <Timer>[];

  String get _owner {
    final auth = ref.read(authProvider);
    return auth is SignedIn ? auth.account.username : '';
  }

  String get _listKey => 'gudvib.outbox.$_owner';
  String _fileKey(String id) => 'gudvib.outbox.file.$id';

  @override
  List<Job> build() {
    ref.watch(
      authProvider.select((a) => a is SignedIn ? a.account.username : ''),
    );
    ref.onDispose(() {
      _again?.cancel();
      _again = null;
      for (final timer in _leaving) {
        timer.cancel();
      }
    });
    Future.microtask(_restore);
    return const [];
  }

  /// What was still waiting when the application was closed.
  Future<void> _restore() async {
    final store = ref.mounted ? ref.read(outboxStoreProvider) : null;
    if (store == null || _owner.isEmpty) return;
    final kept = <Job>[];
    try {
      final raw = await store.get(_listKey);
      if (raw == null) return;
      for (final item in jsonDecode(utf8.decode(raw)) as List) {
        final json = (item as Map).cast<String, Object?>();
        final needs = json['voice'] != null || json['media'] != null;
        final bytes = needs
            ? await store.get(_fileKey(json['id']! as String))
            : null;
        if (needs && bytes == null) continue;
        kept.add(Job.fromJson(json, bytes));
      }
    } catch (_) {
      return;
    }
    if (!ref.mounted) return;
    final known = {for (final job in state) job.id};
    state = [...kept.where((j) => !known.contains(j.id)), ...state];
    for (final job in kept.where((j) => !j.failed)) {
      unawaited(_queue(job));
    }
  }

  Future<void> _write() async {
    final store = ref.mounted ? ref.read(outboxStoreProvider) : null;
    if (store == null || _owner.isEmpty) return;
    try {
      await store.put(
        _listKey,
        utf8.encode(
          jsonEncode([
            for (final job in state)
              if (!job.done) job.toJson(),
          ]),
        ),
      );
    } catch (_) {
      // Only not there if the application is closed before it leaves.
    }
  }

  void _changed() {
    if (ref.mounted) state = [...state];
  }

  void _drop(Job job) {
    if (!ref.mounted) return;
    state = [
      for (final other in state)
        if (other.id != job.id) other,
    ];
    unawaited(_write());
    unawaited(
      ref
          .read(outboxStoreProvider)
          ?.delete(_fileKey(job.id))
          .catchError((_) {}),
    );
  }

  /// Takes [job] and sends it as soon as it can. Completes with why it was
  /// refused, or null: it left, or it waits for the network.
  Future<Object?> submit(Job job) {
    state = [...state, job];
    unawaited(_keep(job));
    return _queue(job, asked: true);
  }

  Future<void> _keep(Job job) async {
    final bytes = job.bytes;
    if (bytes != null) {
      try {
        await ref.read(outboxStoreProvider)?.put(_fileKey(job.id), bytes);
      } catch (_) {}
    }
    await _write();
  }

  /// A refused one, tried once more or thrown away.
  void retry(Job job) {
    job.failed = false;
    _changed();
    unawaited(_queue(job));
  }

  void discard(Job job) => _drop(job);

  Future<Object?> _queue(Job job, {bool asked = false}) {
    final result = Completer<Object?>();
    final before = _turns[job.target] ?? Future<void>.value();
    _turns[job.target] = before.then((_) async {
      result.complete(await _run(job, asked: asked));
    });
    return result.future;
  }

  bool _there(Job job) => state.any((j) => j.id == job.id);

  Future<Object?> _run(Job job, {required bool asked}) async {
    if (!ref.mounted || !_there(job) || job.done || job.failed) return null;
    if (!_running.add(job.id)) return null;
    try {
      switch (job.kind) {
        case JobKind.chat:
          await _message(job);
        case JobKind.channel:
          await _publication(job);
      }
      return null;
    } on AuthFailure catch (error) {
      if (error.unreachable) {
        _later();
        return null;
      }
      return _refused(job, error, asked);
    } catch (error) {
      return _refused(job, error, asked);
    } finally {
      _running.remove(job.id);
    }
  }

  /// Said to whoever waits; kept, marked, when nobody does.
  Object _refused(Job job, Object error, bool asked) {
    if (asked) {
      _drop(job);
    } else {
      job.failed = true;
      _changed();
      unawaited(_write());
    }
    return error;
  }

  void _later() {
    _again ??= Timer(outboxRetry, () {
      _again = null;
      if (!ref.mounted) return;
      for (final job in state) {
        if (!job.done && !job.failed && !_running.contains(job.id)) {
          unawaited(_queue(job));
        }
      }
    });
  }

  Future<void> _message(Job job) async {
    final chats = ref.read(chatsProvider);
    if (chats.loading) {
      _later();
      return;
    }
    final send = ref.read(chatsProvider.notifier);
    // Sent before the application was closed.
    if (chats.byId(job.target)?.message(job.id) == null) {
      if (job.voice case final voice?) {
        await send.sendVoice(
          job.target,
          voice,
          replyTo: job.replyTo,
          messageId: job.id,
        );
      } else if (job.media case final media?) {
        await send.sendMedia(
          job.target,
          media,
          caption: job.text,
          replyTo: job.replyTo,
          messageId: job.id,
        );
      } else {
        await send.send(
          job.target,
          job.text,
          replyTo: job.replyTo,
          messageId: job.id,
        );
      }
    }
    _drop(job);
  }

  Future<void> _publication(Job job) async {
    final repository = ref.read(channelsRepositoryProvider);
    if (repository == null) return;
    var file = job.media;
    if (job.voice case final voice?) {
      // Its length is kept in its name.
      final end = voice.mime == 'audio/webm' ? 'webm' : 'm4a';
      file = MediaDraft(
        bytes: Uint8List.fromList(voice.bytes),
        mime: voice.mime,
        width: 0,
        height: 0,
        name: 'vocal-${voice.seconds}.$end',
      );
    }
    if (file != null && job.uploaded == null) {
      job.uploaded = await repository.upload(file);
      unawaited(_write());
    }
    // Made here, once: subscribers then ask nothing of the linked site.
    final preview =
        file == null &&
            job.statusDays == null &&
            ref.read(preferencesProvider).linkPreviews
        ? await previewFor(job.text)
        : null;
    await repository.publish(
      job.target,
      job.text,
      signed: job.signed,
      comments: job.comments,
      preview: preview,
      media: job.uploaded,
      statusDays: job.statusDays,
      style: job.style,
      clientId: job.id,
    );
    if (!ref.mounted) return;
    job.done = true;
    _changed();
    unawaited(_write());
    _leaving.add(Timer(const Duration(seconds: 20), () => _drop(job)));
  }
}

final outboxProvider = NotifierProvider<Outbox, List<Job>>(Outbox.new);
