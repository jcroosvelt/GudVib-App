import '../../channels/channels_repository.dart';

import 'dart:async';

// What links the status screens to the encrypted conversations.
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_animation.dart';
import '../../../core/widgets/status_preview.dart';
import '../../../core/widgets/status_style.dart';
import '../../../core/widgets/status_viewer.dart';
import '../../../l10n/app_localizations.dart';
import '../../scheduled/schedule_ui.dart';
import '../../scheduled/scheduled.dart';
import '../../premium/premium.dart';
import '../../account/failure_message.dart';
import '../../account/avatars.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/chat_models.dart';
import '../../chats/data/messaging.dart';
import '../../media/data/media_models.dart';
import '../../media/data/media_platform.dart';
import '../../media/presentation/pick_media.dart';
import '../../settings/preferences.dart';
import '../data/status_models.dart';
import 'text_status_editor.dart';
import 'voice_status_sheet.dart';

/// The statuses of one person or group.
class Stories {
  Stories({
    required this.key,
    required this.name,
    required this.posts,
    this.group = false,
    this.chat,
  });

  /// Account, or group.
  final String key;
  final String name;
  final bool group;

  /// Where the picture comes from.
  final Conversation? chat;

  /// Oldest first.
  final List<StatusPost> posts;

  bool get unseen => posts.any((p) => !p.seen);
  DateTime get last => posts.last.at;
}

/// Mine, then everyone else's: unseen first, the latest first.
({List<StatusPost> mine, List<Stories> others}) sortStories(ChatsState state) {
  final mine = <StatusPost>[];
  final groups = <String, Stories>{};
  for (final post in state.statuses) {
    final group = post.group;
    if (post.mine && group == null) {
      mine.add(post);
      continue;
    }
    final chat = group != null
        ? state.byId(group)
        : state.conversations
              .where((c) => !c.isGroup && c.peerId == post.author)
              .firstOrNull;
    if (chat == null || chat.left) continue;
    final key = group ?? post.author;
    (groups[key] ??= Stories(
      key: key,
      name: chat.displayName,
      group: group != null,
      chat: chat,
      posts: [],
    )).posts.add(post);
  }
  final others = groups.values.toList()
    ..sort(
      (a, b) =>
          a.unseen != b.unseen ? (a.unseen ? -1 : 1) : b.last.compareTo(a.last),
    );
  return (mine: mine, others: others);
}

String ago(AppLocalizations l10n, DateTime at) {
  final past = DateTime.now().difference(at);
  if (past.inMinutes < 1) return l10n.justNow;
  if (past.inHours < 1) return l10n.minutesAgo(past.inMinutes);
  return l10n.hoursAgo(past.inHours);
}

class _Actions extends ReelActions {
  const _Actions(this.ref, this.l10n, this.posts);

  final ProviderContainer ref;
  final AppLocalizations l10n;

  /// By the id of their part.
  final Map<String, StatusPost> posts;

  ChatsController get _chats => ref.read(chatsProvider.notifier);
  StatusPost _post(ReelPart part) => posts[part.id]!;

  Future<String?> _try(Future<String?> Function() action) async {
    try {
      return await action();
    } on AuthFailure catch (error) {
      return mediaFailureMessage(l10n, error);
    } on ChatFailure catch (error) {
      return error.problem == ChatProblem.adminsOnly
          ? l10n.adminsOnly
          : l10n.peerNotReady;
    }
  }

  @override
  void shown(Reel reel, ReelPart part) {
    final post = _post(part);
    if (!post.mine && !post.seen) _chats.seeStatus(post);
  }

  @override
  Future<String?> like(Reel reel, ReelPart part, bool liked) => _try(() async {
    await _chats.seeStatus(_post(part), liked: liked);
    return null;
  });

  @override
  Future<String?> reply(Reel reel, ReelPart part, String text) =>
      _try(() async {
        final post = _post(part);
        final group = ref.read(chatsProvider).byId(post.group ?? '');
        if (group?.hides(post.author) ?? false) return l10n.anonymousNoReply;
        await _chats.replyToStatus(post, text);
        return l10n.replySent;
      });

  @override
  Future<String?> repost(Reel reel, ReelPart part) => _try(() async {
    final post = _post(part);
    final voice = post.voiceSeconds == null
        ? null
        : await ref.read(chatsProvider).messaging!.statusVoice(post);
    final file = post.media;
    Uint8List? bytes;
    if (file != null) {
      // Encrypted again: the new readers are not those of the original.
      bytes = await ref.read(chatsProvider).messaging!.mediaBytes(file);
      if (bytes == null) return l10n.mediaGone;
    }
    final reached = await _chats.publishStatus(
      text: post.text,
      media: file == null
          ? null
          : MediaDraft(
              bytes: bytes!,
              mime: file.mime,
              width: file.width,
              height: file.height,
              seconds: file.seconds,
              thumb: file.thumbBytes,
            ),
      // What its author did not allow stays that way.
      downloadable: post.downloadable,
      background: post.background,
      font: post.font,
      effect: post.effect,
      motion: post.motion,
      voice: voice,
    );
    await _chats.tellShared(post);
    // Nothing to announce when there was nobody to send it to.
    if (reached < 0) return l10n.statusWaits;
    return reached == 0 ? null : l10n.statusSent(reached);
  });

  @override
  Future<String?> download(Reel reel, ReelPart part) => _try(() async {
    final file = _post(part).media!;
    final bytes = await ref.read(chatsProvider).messaging!.mediaBytes(file);
    if (bytes == null) return l10n.mediaGone;
    return await saveToDevice(bytes, file.mime)
        ? l10n.mediaSaved
        : l10n.mediaNotSaved;
  });

  @override
  Future<String?> delete(Reel reel, ReelPart part) => _try(() async {
    await _chats.deleteStatus(_post(part).id);
    return l10n.statusDeleted;
  });
}

/// Full screen, starting with [start] and going on to the following ones.
void viewStories(
  BuildContext context,
  WidgetRef ref,
  List<Stories> stories, {
  int start = 0,
}) {
  final l10n = AppLocalizations.of(context);
  final state = ref.read(chatsProvider);
  final posts = <String, StatusPost>{};
  ReelPart part(Stories of, StatusPost post) {
    final key = '${post.author} ${post.id}';
    posts[key] = post;
    final font = post.font < statusFonts.length
        ? statusFonts[post.font].$2
        : null;
    final author = post.mine
        ? l10n.you
        : of.chat?.members[post.author]?.displayName;
    return ReelPart(
      id: key,
      ago: of.group && author != null
          ? '$author · ${ago(l10n, post.at)}'
          : ago(l10n, post.at),
      text: post.text,
      preview: post.preview,
      noCapture: post.noCapture && !post.mine,
      media: post.media,
      loadMedia: post.media == null
          ? null
          : () => state.messaging!.mediaBytes(post.media!),
      downloadable: post.downloadable,
      colors: statusColorsAt(post.background),
      font: font,
      effect: TextEffect.values.asNameMap()[post.effect] ?? TextEffect.none,
      motion: TextMotion.values.asNameMap()[post.motion] ?? TextMotion.none,
      voice: post.voiceSeconds == null
          ? null
          : () => state.messaging!.statusVoice(post),
      voiceLabel: post.voiceSeconds == null
          ? ''
          : Voice(const [], '', post.voiceSeconds!).label,
      liked: post.liked,
      viewers: !post.mine
          ? null
          : [
              for (final MapEntry(:key, :value) in post.viewers.entries)
                (name: _nameOf(state, key, post.group), liked: value),
            ],
    );
  }

  final me = _me(context);
  openReels(
    context,
    [
      for (final entry in stories)
        Reel(
          key: entry.key,
          name: entry.name,
          username: entry.chat?.username ?? '',
          group: entry.group,
          mine: entry.posts.every((p) => p.mine),
          image: entry.chat?.photoBytes,
          photo: false,
          face: entry.group
              ? null
              : entry.posts.every((p) => p.mine)
              ? PersonAvatar(me.username, me.name, radius: 20)
              : PersonAvatar(
                  entry.chat?.username ?? '',
                  entry.name,
                  radius: 20,
                ),
          first: max(0, entry.posts.indexWhere((p) => !p.seen)),
          parts: [for (final post in entry.posts) part(entry, post)],
        ),
    ],
    start,
    _Actions(ProviderScope.containerOf(context, listen: false), l10n, posts),
  );
}

({String username, String name}) _me(BuildContext context) {
  final auth = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(authProvider);
  return auth is SignedIn
      ? (username: auth.account.username, name: auth.account.displayName)
      : (username: '', name: '');
}

/// The name to give a viewer. In a group, an anonymous owner stays "Admin",
/// even to someone who is also connected to them.
String _nameOf(ChatsState state, String userId, String? group) {
  final place = state.byId(group ?? '');
  if (place != null && place.hides(userId)) {
    return place.members[userId]!.displayName;
  }
  // Seen in a group: their handle, as everywhere in it.
  if (place?.members[userId] case final member?) return member.displayName;
  for (final chat in state.conversations) {
    if (!chat.isGroup && chat.peerId == userId) return chat.displayName;
    final member = chat.members[userId];
    if (member != null) return member.displayName;
  }
  return '?';
}

/// My own statuses, to contacts.
void viewMine(BuildContext context, WidgetRef ref, List<StatusPost> mine) {
  final l10n = AppLocalizations.of(context);
  viewStories(context, ref, [
    Stories(key: 'me', name: l10n.myStatus, posts: mine),
  ]);
}

/// A status of a public group or a channel, by those who run it. It leaves
/// on its own: [send] only hands it over.
Future<void> addChannelStatus(
  BuildContext context, {
  required String name,
  required void Function(
    String text,
    MediaDraft? media,
    int days,
    OfficialStyle? style,
  )
  send,
}) async {
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  var days = 1;
  final kind = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              l10n.statusIn(name),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(l10n.statusLasts),
          ),
          if (premiumActive)
            StatefulBuilder(
              builder: (context, update) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SegmentedButton<int>(
                  segments: [
                    for (final value in const [1, 3, maxStatusDays])
                      ButtonSegment(
                        value: value,
                        label: Text(l10n.statusDays(value)),
                      ),
                  ],
                  selected: {days},
                  onSelectionChanged: (chosen) =>
                      update(() => days = chosen.first),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _kind(
                  sheet,
                  'text',
                  Icons.text_fields,
                  l10n.textStatus,
                  const Color(0xFF0B45E6),
                ),
                _kind(
                  sheet,
                  'media',
                  Icons.photo_camera,
                  l10n.photoOrVideoStatus,
                  const Color(0xFF6A1B9A),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  if (kind == null || !context.mounted) return;
  if (kind == 'media') {
    final picked = await composeMedia(
      context,
      status: true,
      onEach: (media) => send(media.caption, media.draft, days, null),
    );
    if (picked != null) send(picked.caption, picked.draft, days, null);
    return;
  }
  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => TextStatusEditor(
        onPublish: (draft) async {
          send(draft.text, null, days, (
            background: draft.background,
            font: draft.font,
            effect: draft.effect.name,
            motion: draft.motion.name,
          ));
          return true;
        },
      ),
    ),
  );
}

/// A round button showing only its icon; [label] is for screen readers and on
/// a long press.
Widget _kind(
  BuildContext sheet,
  String value,
  IconData icon,
  String label,
  Color color,
) => DecoratedBox(
  decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  child: IconButton(
    tooltip: label,
    iconSize: 30,
    padding: const EdgeInsets.all(18),
    color: Colors.white,
    icon: Icon(icon),
    onPressed: () => Navigator.pop(sheet, value),
  ),
);

/// Asks what kind of status, then publishes it: to contacts, or in [group].
Future<void> addStatus(
  BuildContext context,
  WidgetRef ref, {
  Conversation? group,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final chats = ref.read(chatsProvider.notifier);
  final prefs = ref.read(preferencesProvider);
  final reachable = group != null ? 1 : chats.statusTargets().length;
  // With Premium, a status may stay longer than a day.
  var days = 1;
  final kind = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              group == null ? l10n.newStatus : l10n.statusIn(group.displayName),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              group != null
                  ? l10n.statusLasts
                  : prefs.statusAudience == StatusAudience.nobody
                  ? l10n.audienceOnlyMe
                  : l10n.audienceCount(reachable),
            ),
          ),
          if (premiumActive)
            StatefulBuilder(
              builder: (context, update) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SegmentedButton<int>(
                  segments: [
                    for (final value in const [1, 3, maxStatusDays])
                      ButtonSegment(
                        value: value,
                        label: Text(l10n.statusDays(value)),
                      ),
                  ],
                  selected: {days},
                  onSelectionChanged: (chosen) =>
                      update(() => days = chosen.first),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _kind(
                  sheet,
                  'text',
                  Icons.text_fields,
                  l10n.textStatus,
                  const Color(0xFF0B45E6),
                ),
                _kind(
                  sheet,
                  'voice',
                  Icons.mic,
                  l10n.voiceStatus,
                  const Color(0xFFFB8C00),
                ),
                _kind(
                  sheet,
                  'media',
                  Icons.photo_camera,
                  l10n.photoOrVideoStatus,
                  const Color(0xFF6A1B9A),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  if (kind == null || !context.mounted) return;

  Future<bool> publish(Future<int> Function() send) async {
    try {
      final reached = await send();
      if (group != null || reached != 0) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              reached < 0
                  ? l10n.statusWaits
                  : group == null
                  ? l10n.statusSent(reached)
                  : l10n.statusInGroup,
            ),
          ),
        );
      }
      return true;
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(mediaFailureMessage(l10n, error))),
      );
    } on ChatFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.problem == ChatProblem.adminsOnly
                ? l10n.adminsOnly
                : l10n.peerNotReady,
          ),
        ),
      );
    }
    return false;
  }

  Future<bool> later(
    Schedule schedule, {
    String text = '',
    Map<String, Object?> options = const {},
    List<MediaDraft> media = const [],
    Voice? voice,
  }) async =>
      context.mounted &&
      await keepForLater(
        context,
        ScheduledKind.status,
        group?.id ?? '',
        schedule,
        text: text,
        options: {'days': days, ...options},
        media: media,
        voice: voice,
      );

  if (kind == 'media') {
    var queue = Future<void>.value();
    final picked = await composeMedia(
      context,
      status: true,
      schedulable: true,
      onScheduled: (drafts, caption, schedule) =>
          later(schedule, text: caption, media: drafts),
      onEach: (media) => queue = queue.then(
        (_) => publish(
          () => chats.publishStatus(
            days: days,
            media: media.draft,
            text: media.caption,
            group: group?.id,
          ),
        ),
      ),
    );
    if (picked == null) return;
    if (picked.schedule case final schedule?) {
      await later(
        schedule,
        text: picked.caption,
        options: {'downloadable': picked.download},
        media: [picked.draft],
      );
      return;
    }
    await publish(
      () => chats.publishStatus(
        days: days,
        media: picked.draft,
        text: picked.caption,
        downloadable: picked.download,
        group: group?.id,
      ),
    );
  } else if (kind == 'voice') {
    final recorded = await showModalBottomSheet<(Voice, int, Schedule?)>(
      context: context,
      useRootNavigator: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => const VoiceStatusSheet(),
    );
    if (recorded == null) return;
    if (recorded.$3 case final schedule?) {
      await later(
        schedule,
        options: {'background': recorded.$2},
        voice: recorded.$1,
      );
      return;
    }
    await publish(
      () => chats.publishStatus(
        days: days,
        voice: recorded.$1,
        background: recorded.$2,
        group: group?.id,
      ),
    );
  } else {
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => TextStatusEditor(
          onSchedule: (draft, schedule) => later(
            schedule,
            text: draft.text,
            options: {
              'background': draft.background,
              'font': draft.font,
              'effect': draft.effect.name,
              'motion': draft.motion.name,
            },
          ),
          // The page closes at once; it leaves on its own.
          onPublish: (draft) async {
            unawaited(
              publish(
                () => chats.publishStatus(
                  days: days,
                  text: draft.text,
                  background: draft.background,
                  font: draft.font,
                  effect: draft.effect.name,
                  motion: draft.motion.name,
                  group: group?.id,
                ),
              ),
            );
            return true;
          },
        ),
      ),
    );
  }
}
