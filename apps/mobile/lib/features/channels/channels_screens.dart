import 'dart:async';

import '../notifications/data/phone_notices.dart';
import '../../core/network/connection.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../groups/presentation/group_photo_button.dart';
import '../groups/presentation/group_photo.dart';
import '../../core/theme/name_colors.dart';
import '../../core/widgets/swipe_to_reply.dart';
import '../../core/widgets/photo_view.dart';
import '../../core/widgets/ask_text.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/info_parts.dart';
import '../../core/widgets/wallpaper.dart';
import '../../core/widgets/menu_item.dart';
import '../../l10n/app_localizations.dart';
import '../scheduled/schedule_ui.dart';
import '../scheduled/scheduled.dart';
import '../account/failure_message.dart';
import '../auth/data/auth_repository.dart';
import '../browser/link_card.dart';
import '../browser/link_text.dart';
import '../calls/data/call_tone.dart';
import '../chats/data/chat_models.dart';
import '../chats/data/voice_recorder.dart';
import '../outbox/outbox.dart';
import '../media/data/media_models.dart';
import '../media/presentation/pick_media.dart';
import '../groups/presentation/group_kind_choice.dart';
import '../groups/presentation/new_group_screen.dart';
import '../chats/presentation/bubble_shapes.dart';
import '../chats/presentation/chat_options.dart';
import '../chats/presentation/composer_bar.dart';
import '../stories/presentation/status_actions.dart';
import '../settings/preferences.dart';
import 'channels_repository.dart';
import 'adult.dart';
import 'post_media.dart';
import '../official/official.dart';
import '../update/update_button.dart';

Future<void> _push(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Runs a call and says why it failed. True when it went through.
Future<bool> _try(BuildContext context, Future<void> Function() call) async {
  try {
    await call();
    return true;
  } on AuthFailure catch (error) {
    // Looked up only now: this also runs from initState.
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
    return false;
  }
}

String _reason(AppLocalizations l10n, String code) => switch (code) {
  'spam' => l10n.reasonSpam,
  'abuse' => l10n.reasonAbuse,
  'illegal' => l10n.reasonIllegal,
  'sexual' => l10n.reasonSexual,
  'violence' => l10n.reasonViolence,
  _ => l10n.reasonOther,
};

String _count(AppLocalizations l10n, Channel channel) => channel.group
    ? l10n.memberCount(channel.subscribers)
    : l10n.subscriberCount(channel.subscribers);

/// A row drawn as a group's: picture, name, latest publication, time, count.
class ChannelTile extends StatelessWidget {
  const ChannelTile(this.channel, this.onTap, {super.key});

  final Channel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);
    final at = channel.lastAt;
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.m),
      minVerticalPadding: 10,
      horizontalTitleGap: 12,
      leading: channel.official != null
          ? OfficialAvatar(channel.official!)
          : Avatar(
              channel.name,
              photo: false,
              group: true,
              image: channel.photoBytes,
            ),
      title: Row(
        spacing: 4,
        children: [
          // A channel or a group, at a glance.
          if (channel.official == null)
            Icon(
              channel.group ? Icons.group_outlined : Icons.campaign_outlined,
              size: 15,
              color: scheme.onSurfaceVariant,
              semanticLabel: channel.group ? l10n.kindGroup : l10n.kindChannel,
            ),
          Flexible(
            child: Text(
              channel.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
          if (channel.adult)
            Text(
              '18+',
              style: TextStyle(
                color: scheme.error,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          if (channel.official != null)
            const OfficialBadge()
          else if (channel.verified)
            const Icon(Icons.verified, size: 16, color: Color(0xFF1D9BF0)),
          if (channel.muted) const Icon(Icons.volume_off, size: 14),
        ],
      ),
      subtitle: Text(
        channel.lastText ?? _count(l10n, channel),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
      // Very large text shrinks the time and the count rather than spilling.
      trailing: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (at != null)
              Text(
                DateUtils.isSameDay(at, DateTime.now())
                    ? dates.formatTimeOfDay(TimeOfDay.fromDateTime(at))
                    : dates.formatShortMonthDay(at),
                style: small,
              ),
            const SizedBox(height: 6),
            if (channel.unread > 0 && !channel.muted)
              Badge(
                largeSize: 20,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                label: Text('${channel.unread}'),
                backgroundColor: scheme.primary,
                textColor: scheme.onPrimary,
              )
            else
              const SizedBox(height: 18),
          ],
        ),
      ),
      onTap: onTap,
    );
  }
}

/// Opens a screen over the list, then reads the list again.
Future<void> openFromSpaces(
  BuildContext context,
  WidgetRef ref,
  Widget screen,
) async {
  await _push(context, screen);
  ref.invalidate(myChannelsProvider);
}

class NewChannelScreen extends ConsumerStatefulWidget {
  const NewChannelScreen({this.group = false, super.key});

  /// Makes a public group instead.
  final bool group;

  @override
  ConsumerState<NewChannelScreen> createState() => _NewChannelState();
}

class _NewChannelState extends ConsumerState<NewChannelScreen> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  final _handle = TextEditingController();
  var _adult = false;
  var _anonymous = false;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    _handle.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final repository = ref.read(channelsRepositoryProvider);
    if (repository == null || _busy) return;
    final name = _name.text.trim();
    final handle = _handle.text.trim().toLowerCase().replaceFirst('@', '');
    if (name.isEmpty || !RegExp(r'^[a-z][a-z0-9_.]{2,29}$').hasMatch(handle)) {
      setState(() => _error = l10n.channelFieldsError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final channel = await repository.create(
        name,
        _about.text.trim(),
        handle,
        group: widget.group,
        adult: _adult,
        anonymous: widget.group && _anonymous,
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => ChannelScreen(channel.id)),
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (error.status) {
          409 => l10n.channelHandleTaken,
          402 => widget.group ? l10n.groupLimit : l10n.channelLimit,
          _ => failureMessage(l10n, error.reason),
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(widget.group ? l10n.createPublicGroup : l10n.createChannel),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.l),
        children: [
          if (widget.group)
            GroupKindChoice(
              public: true,
              onChanged: (_) => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => const NewGroupScreen()),
              ),
            ),
          TextField(
            textCapitalization: TextCapitalization.sentences,
            controller: _name,
            maxLength: 60,
            decoration: InputDecoration(
              labelText: widget.group ? l10n.groupName : l10n.channelName,
            ),
          ),
          TextField(
            textCapitalization: TextCapitalization.sentences,
            controller: _about,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(labelText: l10n.channelAbout),
          ),
          TextField(
            controller: _handle,
            maxLength: 30,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: widget.group
                  ? l10n.publicGroupHandle
                  : l10n.channelHandle,
              helperText: widget.group ? null : l10n.channelPublicHint,
              helperMaxLines: 2,
              prefixText: '@',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.adultOnly),
            subtitle: Text(l10n.adultOnlyHint),
            value: _adult,
            onChanged: (on) async {
              if (on && !await ensureAdult(context, ref)) return;
              if (mounted) setState(() => _adult = on);
            },
          ),
          if (widget.group)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.anonymousOwner),
              subtitle: Text(l10n.anonymousOwnerHint),
              value: _anonymous,
              onChanged: (on) => setState(() => _anonymous = on),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Text(
                widget.group
                    ? l10n.publicGroupNotEncrypted
                    : l10n.channelNotEncrypted,
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: Spacing.s),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: Spacing.m),
          FilledButton(
            onPressed: _busy ? null : _create,
            child: Text(
              widget.group ? l10n.createPublicGroup : l10n.createChannel,
            ),
          ),
        ],
      ),
    );
  }
}

/// Channels by name: anyone may follow any of them.
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({this.groups, super.key});

  /// Public groups only, channels only, or both.
  final bool? groups;

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverState();
}

class _DiscoverState extends ConsumerState<DiscoverScreen> {
  final _query = TextEditingController();
  Timer? _wait;
  List<Channel>? _found;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final asked = _query.text;
    await _try(context, () async {
      final found =
          await ref
              .read(channelsRepositoryProvider)
              ?.discover(
                asked,
                group: widget.groups,
                adult: ref.read(preferencesProvider).showAdult,
              ) ??
          const <Channel>[];
      if (mounted && asked == _query.text) setState(() => _found = found);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(switch (widget.groups) {
        null => l10n.discover,
        true => l10n.findGroups,
        false => l10n.findChannels,
      }),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.m),
        children: [
          TextField(
            controller: _query,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: l10n.channelSearchHint,
            ),
            onChanged: (_) {
              _wait?.cancel();
              _wait = Timer(const Duration(milliseconds: 400), _search);
            },
          ),
          const SizedBox(height: Spacing.s),
          if (_found != null && _found!.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Spacing.l),
              child: Text(switch (widget.groups) {
                null => l10n.nothingFound,
                true => l10n.noPublicGroupFound,
                false => l10n.noChannelFound,
              }, textAlign: TextAlign.center),
            ),
          for (final channel in _found ?? const <Channel>[])
            ChannelTile(
              channel,
              () => _push(context, ChannelScreen(channel.id)),
            ),
        ],
      ),
    );
  }
}

class ChannelScreen extends ConsumerStatefulWidget {
  /// The one being read: nothing of it needs to be announced.
  static String? onScreen;

  const ChannelScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ChannelScreen> createState() => _ChannelState();
}

class _ChannelState extends ConsumerState<ChannelScreen> {
  final _text = TextEditingController();
  Channel? _channel;

  /// Newest first.
  List<ChannelPost> _posts = const [];
  final _arrived = <String>{};
  var _more = false;
  var _signed = false;

  /// Followers comment only where those who run the channel allow it.
  var _comments = false;
  String? _failed;

  /// Whether the warning of an adult place was passed.
  var _entered = false;

  /// Nothing of an adult place is read before entering it. Those who run it
  /// are inside already.
  bool get _outside =>
      (_channel?.adult ?? false) && !(_channel?.runs ?? false) && !_entered;

  ChannelsRepository get _repository => ref.read(channelsRepositoryProvider)!;

  Timer? _fresh;

  VoiceRecorder? _recorder;
  Timer? _tick;

  /// Seconds recorded, while recording.
  int? _recording;

  @override
  void initState() {
    super.initState();
    ChannelScreen.onScreen = widget.id;
    unawaited(
      clearNotices(widget.id, ['channel', 'official', 'reply', 'chat']),
    );
    unawaited(_recall());
    _load();
    // A group is a conversation: what others write appears by itself.
    _fresh = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  /// Brings in the file of a publication shown, when the choices allow it.
  Future<void> _keepPost(MediaRef media) async {
    final repository = _repository;
    final prefs = ref.read(preferencesProvider);
    final group = _channel?.group == true;
    final network = await ref.read(networkProvider)();
    final allowed = prefs.downloadsOn(network)?.allows(media) ?? false;
    if (!await repository.keepFile(media, allowed: allowed)) return;
    final gallery = group ? prefs.saveGroups : prefs.saveChannels;
    await repository.shelve(media, private: !gallery.allows(media));
  }

  Future<void> _refresh() async {
    final talks = _channel?.group == true || _channel?.official != null;
    if (_outside || !talks || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    try {
      final (latest, more) = await _repository.posts(widget.id);
      if (!mounted) return;
      setState(() {
        // Earlier pages already read stay below the latest one.
        final older = [
          if (more && latest.isNotEmpty)
            for (final post in _posts)
              if (post.publishAt.isBefore(latest.last.publishAt)) post,
        ];
        if (older.isEmpty) _more = more;
        _posts = [...latest, ...older];
      });
    } on AuthFailure {
      // The next round, or pulling down, will say.
    }
  }

  @override
  void dispose() {
    if (ChannelScreen.onScreen == widget.id) ChannelScreen.onScreen = null;
    _fresh?.cancel();
    _tick?.cancel();
    _recorder?.dispose();
    _text.dispose();
    super.dispose();
  }

  /// What was read the last time, shown before the network answers.
  Future<void> _recall() async {
    final kept = await _repository.peek(widget.id);
    if (kept == null || !mounted || _channel != null) return;
    final (channel, posts, more) = kept;
    if (channel.adult && !channel.runs && !_entered) return;
    setState(() {
      _channel = channel;
      _posts = posts;
      _more = more;
    });
  }

  Future<void> _load() async {
    try {
      // Asked together: one round of the network instead of two.
      // Only once it is known: nothing of an adult place is read before.
      final known = _channel;
      final latest = known != null && (!known.adult || known.runs)
          ? _repository.posts(widget.id)
          : null;
      latest?.ignore();
      final channel = await _repository.read(widget.id);
      if (!mounted) return;
      if (channel.adult && !channel.runs && !_entered) {
        setState(() {
          _channel = channel;
          _posts = const [];
          _failed = null;
        });
        return;
      }
      final (posts, more) = await (latest ?? _repository.posts(widget.id));
      if (!mounted) return;
      setState(() {
        _channel = channel;
        _posts = posts;
        _more = more;
        _failed = null;
      });
    } on AuthFailure catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(
        () => _failed = error.status == 404
            ? l10n.channelGone
            : failureMessage(l10n, error.reason),
      );
    }
  }

  Future<void> _enter() async {
    if (!await ensureAdult(context, ref) || !mounted) return;
    setState(() => _entered = true);
    await _load();
  }

  Future<void> _older() => _try(context, () async {
    final (posts, more) = await _repository.posts(
      widget.id,
      _posts.last.publishAt,
    );
    if (mounted) {
      setState(() {
        _posts = [..._posts, ...posts];
        _more = more;
      });
    }
  });

  /// Does it, then reads the channel again.
  Future<bool> _do(Future<void> Function() call) async {
    final done = await _try(context, call);
    if (done && mounted) await _load();
    return done;
  }

  Future<void> _join() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repository.subscribe(widget.id);
      if (mounted) await _load();
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (error.status) {
            403 when _channel?.adult ?? false => l10n.adultRefused,
            403 => l10n.groupRemoved,
            409 => l10n.groupFull,
            _ => failureMessage(l10n, error.reason),
          }),
        ),
      );
    }
  }

  Future<void> _status(Channel channel) => addChannelStatus(
    context,
    name: channel.name,
    send: (text, media, days, style) => unawaited(
      _leave(
        Job(
          kind: JobKind.channel,
          target: widget.id,
          text: text,
          media: media,
          signed: false,
          comments: false,
          statusDays: days,
          style: style,
        ),
      ),
    ),
  );

  Job _job({String text = '', MediaDraft? media, Voice? voice}) => Job(
    kind: JobKind.channel,
    target: widget.id,
    text: text,
    media: media,
    voice: voice,
    signed: _signed,
    comments: _comments,
  );

  /// Hands [job] to what sends. False, saying why, when it is refused.
  Future<bool> _leave(Job job) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final refused = await ref.read(outboxProvider.notifier).submit(job);
    if (refused == null) return true;
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (refused) {
          AuthFailure(status: 413) => l10n.mediaTooLarge,
          AuthFailure(status: 503) => l10n.mediaOff,
          AuthFailure(:final reason) => failureMessage(l10n, reason),
          _ => l10n.messageNotSent,
        }),
      ),
    );
    return false;
  }

  /// What is written leaves the field at once, network or not.
  Future<void> _publish() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _text.clear();
    if (!await _leave(_job(text: text)) && mounted) {
      _text.text = [text, if (_text.text.isNotEmpty) _text.text].join('\n');
    }
  }

  /// A file, with what is written as its caption. It uploads by itself.
  Future<void> _publishFile(
    MediaDraft draft,
    String caption, [
    Schedule? schedule,
  ]) async {
    if (schedule != null) {
      await _keep(schedule, text: caption, media: [draft]);
      return;
    }
    await _leave(_job(text: caption, media: draft));
  }

  Future<void> _attach() async {
    final picked = await composeMedia(
      context,
      schedulable: true,
      onScheduled: (drafts, caption, schedule) => _keep(
        schedule,
        text: caption.isNotEmpty ? caption : _text.text.trim(),
        media: drafts,
      ),
      onEach: (media) {
        if (!mounted) return;
        final typed = _text.text.trim();
        if (media.caption.isEmpty) _text.clear();
        unawaited(
          _publishFile(
            media.draft,
            media.caption.isNotEmpty ? media.caption : typed,
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    final typed = _text.text.trim();
    if (picked.caption.isEmpty) _text.clear();
    await _publishFile(
      picked.draft,
      picked.caption.isNotEmpty ? picked.caption : typed,
      picked.schedule,
    );
  }

  Future<void> _record() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final recorder = _recorder ??= VoiceRecorder();
    var started = false;
    try {
      final prefs = ref.read(preferencesProvider);
      started = await recorder.start(
        pauseMusic: prefs.pauseForRecording,
        microphone: prefs.microphone,
      );
    } on Exception {
      started = false;
    }
    if (!mounted) return;
    if (!started) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.microphoneRefused)));
      return;
    }
    setState(() => _recording = 0);
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() => _recording = recorder.seconds);
    });
  }

  Future<void> _recordingLater() async {
    final schedule = await pickSchedule(context);
    if (schedule == null || !mounted) return;
    await _stopRecording(send: true, schedule: schedule);
  }

  Future<void> _stopRecording({required bool send, Schedule? schedule}) async {
    _tick?.cancel();
    setState(() => _recording = null);
    if (!send) return _recorder?.cancel();
    final voice = await _recorder?.stop();
    if (voice == null || !mounted) return;
    if (schedule == null) {
      unawaited(playSendSound());
      await _leave(_job(voice: voice));
      return;
    }
    // Its length is kept in its name.
    final end = voice.mime == 'audio/webm' ? 'webm' : 'm4a';
    await _publishFile(
      MediaDraft(
        bytes: Uint8List.fromList(voice.bytes),
        mime: voice.mime,
        width: 0,
        height: 0,
        name: 'vocal-${voice.seconds}.$end',
      ),
      '',
      schedule,
    );
  }

  /// Whether the server can hold it: a single publication in a channel.
  /// Otherwise this phone keeps it and publishes it at its hour.
  Future<bool> _keep(
    Schedule schedule, {
    String text = '',
    List<MediaDraft> media = const [],
  }) => keepForLater(
    context,
    ScheduledKind.channel,
    widget.id,
    schedule,
    text: text,
    media: media,
    options: {'signed': _signed, 'comments': _comments},
  );

  Future<void> _publishLater() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final schedule = await pickSchedule(context);
    if (schedule == null || !mounted) return;
    if (await _keep(schedule, text: text) && mounted) _text.clear();
  }

  /// What has not left yet, with the clock.
  Widget _pending(Job job) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final voice = job.voice;
    final thumb = job.media?.thumb;
    final outbox = ref.read(outboxProvider.notifier);
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.fromLTRB(56, 4, 12, 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (thumb != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  thumb,
                  width: 180,
                  height: 180,
                  fit: BoxFit.cover,
                ),
              ),
            if (job.statusDays != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  const Icon(Icons.motion_photos_on_outlined, size: 16),
                  Text(
                    l10n.statusSending,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            Text(
              voice?.label ?? (job.text.isEmpty ? '📷' : job.text),
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
            if (job.failed)
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => outbox.retry(job),
                    child: Text(l10n.retry),
                  ),
                  TextButton(
                    onPressed: () => outbox.discard(job),
                    child: Text(l10n.delete),
                  ),
                ],
              )
            else
              Icon(
                job.done ? Icons.check : Icons.schedule,
                size: 14,
                color: scheme.onPrimaryContainer,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _react(ChannelPost post, String emoji) =>
      _try(context, () async {
        final next = await _repository.react(
          widget.id,
          post.id,
          post.myReaction == emoji ? '' : emoji,
        );
        if (mounted) {
          setState(
            () => _posts = [for (final p in _posts) p.id == next.id ? next : p],
          );
        }
      });

  Future<String?> _editText(String text) => showDialog<String>(
    context: context,
    builder: (context) {
      final field = TextEditingController(text: text);
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        content: TextField(
          textCapitalization: TextCapitalization.sentences,
          controller: field,
          maxLines: 6,
          maxLength: 4000,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, field.text.trim()),
            child: Text(l10n.save),
          ),
        ],
      );
    },
  );

  Future<void> _report([String? post]) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.channelReport),
        children: [
          for (final code in channelReportReasons)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, code),
              child: Text(_reason(l10n, code)),
            ),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    if (await _try(
      context,
      () => _repository.report(widget.id, reason, post),
    )) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.channelReported)));
    }
  }

  /// What may be done with one publication.
  List<PopupMenuEntry<String>> _choices(ChannelPost post) {
    final l10n = AppLocalizations.of(context);
    final channel = _channel!;
    return [
      if (channel.forwardingAllowed || channel.runs) ...[
        menuItem('copy', l10n.copy),
        menuItem('share', l10n.share),
      ],
      // In a group, each rewrites only their own words.
      if (channel.group ? post.mine : channel.runs)
        menuItem('edit', l10n.channelEdit),
      if (channel.runs) menuItem('pin', post.pinned ? l10n.unpin : l10n.pin),
      if (channel.runs && !channel.group && channel.commentsEnabled)
        menuItem(
          'comments',
          post.commentsEnabled ? l10n.closeComments : l10n.openComments,
        ),
      if (channel.runs || (channel.group && post.mine))
        menuItem('delete', l10n.delete),
      // An anonymous owner cannot be named, let alone put out.
      if (channel.group &&
          channel.runs &&
          !post.mine &&
          post.authorUsername != null)
        menuItem('expel', l10n.groupExpel),
      if (!channel.runs && !post.mine && channel.official == null)
        menuItem('report', l10n.channelReport),
    ];
  }

  Future<void> _act(ChannelPost post, String choice) async {
    final l10n = AppLocalizations.of(context);
    final channel = _channel!;
    // A shared publication says where it comes from.
    final shared =
        '${post.text}\n\n— ${channel.name}'
        '${channel.handle == null ? '' : ' (@${channel.handle})'}';
    switch (choice) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: shared));
      case 'share':
        await SharePlus.instance.share(ShareParams(text: shared));
      case 'edit':
        final text = await _editText(post.text);
        if (text != null && text.isNotEmpty && mounted) {
          await _do(() => _repository.edit(widget.id, post.id, text: text));
        }
      case 'pin':
        await _do(
          () => _repository.edit(widget.id, post.id, pinned: !post.pinned),
        );
      case 'comments':
        await _do(
          () => _repository.edit(
            widget.id,
            post.id,
            comments: !post.commentsEnabled,
          ),
        );
      case 'delete':
        if (await confirm(
          context,
          l10n.delete,
          l10n.channelDeletePost,
          l10n.delete,
        )) {
          await _do(() => _repository.deletePost(widget.id, post.id));
        }
      case 'expel':
        if (post.authorUsername case final username?
            when await confirm(
              context,
              l10n.groupExpel,
              l10n.groupExpelQuestion(post.author ?? '@$username'),
              l10n.groupExpel,
            )) {
          await _do(() => _repository.expel(widget.id, username));
        }
      case 'report':
        await _report(post.id);
    }
  }

  /// A publication, no larger than what it says: its words, then one small
  /// line with the date, how many saw it, and what can be done with it.
  Widget _post(ChannelPost post) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final channel = _channel!;
    final small = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant);
    final style = ref.watch(preferencesProvider).bubbleStyle;
    final corners = ref.watch(preferencesProvider).bubbleCorners.toDouble();
    final mine = channel.group && post.mine;
    // Nobody answers an official account.
    final reacts =
        channel.reactionsEnabled && channel.official == null && !post.scheduled;
    final comments = post.commentsEnabled && !post.scheduled;
    final choices = _choices(post);
    // Who wrote it, where the name of the page does not already say it.
    final author = channel.group
        ? (post.mine ? null : post.author ?? l10n.groupMember)
        : post.author;
    final wide = post.media != null || post.preview != null;
    final width = MediaQuery.sizeOf(context).width * 0.8;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (author != null)
          Text(
            author,
            style: TextStyle(
              color: nameColor(context, post.authorColor),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        if (post.media case final media?)
          PostFile(
            media,
            () => _repository.mediaBytes(media),
            keep: () => _keepPost(media),
            held: () => _repository.hasFile(media),
          ),
        if (post.text.isNotEmpty) LinkText(post.text),
        if (post.preview case final preview?) LinkCard(preview),
        if (channel.official == officialTeam) UpdateButton(post.id),
        if (reacts && post.reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final (emoji, count) in post.reactions)
                  ChoiceChip(
                    label: Text('$emoji $count', style: small),
                    selected: post.myReaction == emoji,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) => _react(post, emoji),
                  ),
              ],
            ),
          ),
        // Wraps rather than overflows with a long date (another year).
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            if (reacts)
              PopupMenuButton<String>(
                tooltip: l10n.channelAddReaction,
                padding: EdgeInsets.zero,
                onSelected: (emoji) => _react(post, emoji),
                itemBuilder: (context) => [
                  for (final emoji in channelReactions)
                    PopupMenuItem(value: emoji, child: Text(emoji)),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(
                    Icons.add_reaction_outlined,
                    size: 17,
                    color: small.color,
                  ),
                ),
              ),
            const SizedBox(width: 2),
            if (post.pinned) Icon(Icons.push_pin, size: 13, color: small.color),
            // How many saw an official word is for its authors.
            if (channel.official == null || channel.runs) ...[
              Icon(Icons.visibility_outlined, size: 13, color: small.color),
              Text('${post.views}', style: small),
            ],
            Text(_when(post), style: small),
            if (choices.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: l10n.channelPostMenu,
                padding: EdgeInsets.zero,
                constraints: menuWidth,
                onSelected: (choice) => _act(post, choice),
                itemBuilder: (context) => choices,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(Icons.more_vert, size: 16, color: small.color),
                ),
              ),
          ],
        ),
        if (comments)
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
              padding: EdgeInsets.zero,
            ),
            icon: const Icon(Icons.mode_comment_outlined, size: 15),
            label: Text(l10n.channelCommentCount(post.comments)),
            onPressed: () async {
              await _push(context, CommentsScreen(channel, post));
              if (mounted) await _load();
            },
          ),
      ],
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.fromLTRB(mine ? 40 : 14, 3, mine ? 14 : 40, 3),
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 4) + bubbleInsets(style),
        constraints: BoxConstraints(maxWidth: width),
        decoration: bubbleDecoration(
          style,
          corners: corners,
          mine: mine,
          edge: scheme.outline,
          fill: mine ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        ),
        // A file or a link card takes the room; words take only theirs.
        child: wide ? content : IntrinsicWidth(child: content),
      ),
    );
  }

  /// The hour today, else the day as well.
  String _when(ChannelPost post) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final at = post.publishAt;
    final now = DateTime.now();
    final hour = dates.formatTimeOfDay(TimeOfDay.fromDateTime(at));
    return [
      if (post.edited) l10n.channelEdited,
      if (post.scheduled) l10n.channelScheduled,
      if (!DateUtils.isSameDay(at, now))
        at.year == now.year
            ? dates.formatShortMonthDay(at)
            : dates.formatShortDate(at),
      hour,
    ].join(' · ');
  }

  Widget _composer() {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScheduledBar(ScheduledKind.channel, widget.id),
            if (!_channel!.group)
              Wrap(
                spacing: 6,
                children: [
                  if (_channel!.official == null)
                    FilterChip(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLowest,
                      label: Text(l10n.channelSign),
                      selected: _signed,
                      onSelected: (on) => setState(() => _signed = on),
                    ),
                  if (_channel!.commentsEnabled)
                    FilterChip(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLowest,
                      label: Text(l10n.channelAllowComments),
                      selected: _comments,
                      onSelected: (on) => setState(() => _comments = on),
                    ),
                ],
              ),
            if (_recording case final seconds?)
              RecordingBar(
                seconds: seconds,
                sending: false,
                onCancel: () => _stopRecording(send: false),
                onSend: () => _stopRecording(send: true),
                onSendLater: _recordingLater,
              )
            else
              Row(
                spacing: Spacing.s,
                children: [
                  Expanded(
                    child: Material(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLowest,
                      elevation: 1,
                      borderRadius: BorderRadius.circular(28),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 18, right: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                textCapitalization:
                                    TextCapitalization.sentences,
                                controller: _text,
                                minLines: 1,
                                maxLines: 5,
                                maxLength: 4000,
                                decoration: InputDecoration(
                                  hintText: _channel!.group
                                      ? l10n.groupWrite
                                      : l10n.channelWrite,
                                  border: InputBorder.none,
                                  counterText: '',
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.attach,
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                              ),
                              onPressed: _attach,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ValueListenableBuilder(
                    valueListenable: _text,
                    builder: (context, value, _) {
                      final empty = value.text.trim().isEmpty;
                      return IconButton.filled(
                        style: IconButton.styleFrom(
                          fixedSize: const Size(52, 52),
                        ),
                        tooltip: empty
                            ? l10n.voiceMessage
                            : _channel!.group
                            ? l10n.groupSend
                            : l10n.channelPublish,
                        icon: Icon(empty ? Icons.mic : Icons.send),
                        onPressed: empty ? _record : _publish,
                        onLongPress: empty ? null : _publishLater,
                      );
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final channel = _channel;
    final scheme = Theme.of(context).colorScheme;
    final pending = [
      for (final job in ref.watch(outboxProvider))
        if (job.kind == JobKind.channel && job.target == widget.id) job,
    ];
    // Once it has left, the publication itself takes its place.
    ref.listen(outboxProvider, (_, jobs) {
      for (final job in jobs) {
        if (job.target == widget.id && job.done && _arrived.add(job.id)) {
          if (job.statusDays != null) {
            ref.invalidate(officialStatusesProvider);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).statusPublished),
              ),
            );
          }
          unawaited(
            _load().then((_) {
              if (mounted) ref.read(outboxProvider.notifier).discard(job);
            }),
          );
        }
      }
    });
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        titleSpacing: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: channel == null
            ? null
            : InkWell(
                onTap: channel.official == null ? _info : null,
                child: Row(
                  spacing: 10,
                  children: [
                    if (channel.official case final kind?)
                      OfficialAvatar(kind, radius: 22)
                    else
                      Avatar(
                        channel.name,
                        radius: 22,
                        photo: false,
                        group: true,
                        image: channel.photoBytes,
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            spacing: 4,
                            children: [
                              Flexible(
                                child: Text(
                                  channel.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (channel.official != null)
                                const OfficialBadge(),
                            ],
                          ),
                          Text(
                            switch (channel.official) {
                              officialAds => 'Publicité',
                              officialTeam ||
                              officialAdmin => 'Compte officiel',
                              _ => _count(l10n, channel),
                            },
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        actions: [
          if (channel != null && channel.runs && channel.official == null)
            IconButton(
              tooltip: AppLocalizations.of(context).newStatus,
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => _status(channel),
            ),
          // An official account has no page: it can only be silenced.
          if (channel != null && channel.official != null)
            IconButton(
              tooltip: channel.muted ? l10n.unmute : l10n.mute,
              icon: Icon(
                channel.muted
                    ? Icons.notifications_off
                    : Icons.notifications_none,
              ),
              onPressed: () =>
                  _do(() => _repository.mute(widget.id, !channel.muted)),
            )
          else if (channel != null)
            IconButton(
              tooltip: channel.group ? l10n.groupInfo : l10n.channelInfo,
              icon: const Icon(Icons.info_outline),
              onPressed: _info,
            ),
        ],
      ),
      body: Wallpaper(
        chat: widget.id,
        child: _failed != null
            ? EmptyState(
                icon: Icons.campaign_outlined,
                title: _failed!,
                body: '',
              )
            : channel == null
            ? const Center(child: CircularProgressIndicator())
            : _outside
            ? AdultWarning(onEnter: _enter)
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: Material(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          l10n.channelNotEncryptedShort,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        // A group and an official account read as a
                        // discussion: the latest at the bottom.
                        reverse: channel.group || channel.official != null,
                        children: [
                          for (final job in pending.reversed) _pending(job),
                          if (_posts.isEmpty && pending.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(Spacing.xl),
                              child: Text(
                                channel.group
                                    ? l10n.groupNoMessage
                                    : l10n.channelNoPost,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          for (final post in _posts) _post(post),
                          if (_more)
                            TextButton(
                              onPressed: _older,
                              child: Text(l10n.channelOlder),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (channel.runs || (channel.group && channel.role != null))
                    _composer()
                  else if (channel.role == null)
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _join,
                            child: Text(
                              channel.group
                                  ? l10n.groupJoin
                                  : l10n.channelSubscribe,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Future<void> _info() async {
    final left = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(builder: (_) => ChannelInfoScreen(widget.id)),
    );
    if (!mounted) return;
    if (left == true) {
      Navigator.pop(context);
    } else {
      await _load();
    }
  }
}

/// What the channel is, its settings, and the way out. Pops true once left.
class ChannelInfoScreen extends ConsumerStatefulWidget {
  const ChannelInfoScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<ChannelInfoScreen> createState() => _InfoState();
}

class _InfoState extends ConsumerState<ChannelInfoScreen> {
  Channel? _channel;
  List<ChannelAdmin> _admins = const [];

  ChannelsRepository get _repository => ref.read(channelsRepositoryProvider)!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => _try(context, () async {
    final channel = await _repository.read(widget.id);
    // Followers are not told who runs a channel.
    final admins = channel.role == 'owner' || channel.role == 'admin'
        ? await _repository.admins(widget.id)
        : const <ChannelAdmin>[];
    if (mounted) {
      setState(() {
        _channel = channel;
        _admins = admins;
      });
    }
  });

  Future<void> _do(Future<void> Function() call) async {
    if (await _try(context, call) && mounted) await _load();
  }

  Future<void> _photo(Channel channel) async {
    final photo = await changeGroupPhoto(
      context,
      ref,
      current: channel.photoBytes,
    );
    if (photo == null || !mounted) return;
    await _do(() => _repository.update(widget.id, {'photo': photo}));
  }

  Future<void> _write(
    String key,
    String title,
    String current, {
    required int maxLength,
    int maxLines = 1,
    bool required = false,
  }) async {
    final text = await askText(
      context,
      title: title,
      initial: current,
      maxLength: maxLength,
      maxLines: maxLines,
    );
    if (text == null || text == current || required && text.isEmpty) return;
    if (mounted) await _do(() => _repository.update(widget.id, {key: text}));
  }

  Future<void> _leave(Future<void> Function() call) async {
    if (await _try(context, call) && mounted) Navigator.pop(context, true);
  }

  Future<void> _admin() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final field = TextEditingController();
    final role = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.channelAdmins),
        content: TextField(
          controller: field,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: _channel?.group == true
                ? l10n.groupAdminUsername
                : l10n.channelAdminUsername,
            prefixText: '@',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'subscriber'),
            child: Text(l10n.channelRemoveAdmin),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'admin'),
            child: Text(l10n.channelMakeAdmin),
          ),
        ],
      ),
    );
    final username = field.text.trim().replaceFirst('@', '');
    if (role == null || username.isEmpty || !mounted) return;
    if (await _try(
      context,
      () => _repository.setRole(widget.id, username, role),
    )) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.channelAdminSaved)));
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final channel = _channel;
    final owner = channel?.role == 'owner';
    final runs = channel?.runs ?? false;
    Widget option(String label, bool value, String key) => SwitchListTile(
      title: Text(label),
      value: value,
      onChanged: (on) => _do(() => _repository.update(widget.id, {key: on})),
    );
    Widget danger(IconData icon, String label, VoidCallback onTap) => ListTile(
      iconColor: scheme.error,
      textColor: scheme.error,
      leading: Icon(icon),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      onTap: onTap,
    );
    void invite(Channel channel) => SharePlus.instance.share(
      ShareParams(text: '${channel.name} (@${channel.handle}) — GudVib'),
    );
    return BrandScaffold(
      title: Text(channel?.group == true ? l10n.groupInfo : l10n.channelInfo),
      body: channel == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: Spacing.l),
              children: [
                const SizedBox(height: Spacing.l),
                GroupPhotoButton(
                  name: channel.name,
                  image: channel.photoBytes,
                  label: channel.group ? l10n.groupPhoto : l10n.channelPhoto,
                  onTap: runs ? () => _photo(channel) : null,
                  onView: () => viewPhoto(context, channel.photoBytes!),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Balances the pencil, so that the name stays centred.
                    if (runs) const SizedBox(width: 48),
                    Flexible(
                      child: Text(
                        channel.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (runs)
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        tooltip: channel.group
                            ? l10n.renameGroup
                            : l10n.renameChannel,
                        onPressed: () => _write(
                          'name',
                          channel.group ? l10n.groupName : l10n.channelName,
                          channel.name,
                          maxLength: 60,
                          required: true,
                        ),
                      ),
                  ],
                ),
                Text(
                  [
                    if (channel.handle != null) '@${channel.handle}',
                    _count(l10n, channel),
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: Spacing.m),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
                  child: Row(
                    children: [
                      if (channel.role != null)
                        QuickAction(
                          icon: channel.muted
                              ? Icons.volume_off
                              : Icons.volume_up_outlined,
                          label: l10n.mute,
                          selected: channel.muted,
                          onTap: () => _do(
                            () => _repository.mute(widget.id, !channel.muted),
                          ),
                        ),
                      if (channel.handle != null)
                        QuickAction(
                          icon: Icons.ios_share,
                          label: l10n.share,
                          onTap: () => invite(channel),
                        ),
                      if (owner)
                        QuickAction(
                          icon: Icons.person_add_alt_1,
                          label: l10n.channelAdmins,
                          onTap: _admin,
                        ),
                    ],
                  ),
                ),
                InfoCard(
                  children: [
                    if (channel.description.isNotEmpty || runs)
                      ListTile(
                        title: channel.description.isEmpty
                            ? Text(
                                l10n.groupDescriptionAdd,
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : LinkText(channel.description),
                        trailing: runs
                            ? const Icon(Icons.edit_outlined, size: 20)
                            : null,
                        onTap: runs
                            ? () => _write(
                                'description',
                                l10n.channelAbout,
                                channel.description,
                                maxLength: 500,
                                maxLines: 6,
                              )
                            : null,
                      ),
                    ListTile(
                      leading: Icon(Icons.public, color: scheme.primary),
                      title: Text(
                        channel.group
                            ? l10n.publicGroupNotEncrypted
                            : l10n.channelNotEncrypted,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
                if (_admins.isNotEmpty)
                  InfoCard(
                    title: l10n.channelAdmins,
                    children: [
                      for (final admin in _admins)
                        ListTile(
                          leading: Avatar(
                            admin.displayName,
                            radius: 24,
                            photo: false,
                          ),
                          title: Text(
                            admin.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: admin.username.isEmpty
                              ? null
                              : Text('@${admin.username}'),
                          trailing: Text(
                            admin.owner ? l10n.roleOwner : l10n.roleAdmin,
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (runs)
                  InfoCard(
                    children: [
                      if (!channel.group)
                        option(
                          l10n.channelAllowComments,
                          channel.commentsEnabled,
                          'commentsEnabled',
                        ),
                      option(
                        l10n.channelAllowReactions,
                        channel.reactionsEnabled,
                        'reactionsEnabled',
                      ),
                      option(
                        l10n.channelAllowSharing,
                        channel.forwardingAllowed,
                        'forwardingAllowed',
                      ),
                      SwitchListTile(
                        title: Text(l10n.adultOnly),
                        value: channel.adult,
                        onChanged: (on) async {
                          if (on && !await ensureAdult(context, ref)) return;
                          if (!mounted) return;
                          await _do(
                            () => _repository.update(widget.id, {'adult': on}),
                          );
                        },
                      ),
                      if (owner && channel.group)
                        SwitchListTile(
                          title: Text(l10n.anonymousOwner),
                          subtitle: Text(l10n.anonymousOwnerHint),
                          value: channel.ownerAnonymous,
                          onChanged: (on) => _do(
                            () => _repository.update(widget.id, {
                              'ownerAnonymous': on,
                            }),
                          ),
                        ),
                    ],
                  ),
                if (channel.role != null)
                  InfoCard(
                    children: [
                      if (owner)
                        danger(
                          Icons.delete_forever_outlined,
                          channel.group ? l10n.groupDelete : l10n.channelDelete,
                          () async {
                            if (await confirm(
                              context,
                              channel.group
                                  ? l10n.groupDelete
                                  : l10n.channelDelete,
                              channel.group
                                  ? l10n.groupDeleteQuestion
                                  : l10n.channelDeleteQuestion,
                              l10n.delete,
                            )) {
                              await _leave(() => _repository.remove(widget.id));
                            }
                          },
                        )
                      else
                        danger(
                          Icons.logout,
                          channel.group
                              ? l10n.groupLeave
                              : l10n.channelUnsubscribe,
                          () =>
                              _leave(() => _repository.unsubscribe(widget.id)),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class CommentsScreen extends ConsumerStatefulWidget {
  const CommentsScreen(this.channel, this.post, {super.key});

  final Channel channel;
  final ChannelPost post;

  @override
  ConsumerState<CommentsScreen> createState() => _CommentsState();
}

class _CommentsState extends ConsumerState<CommentsScreen> {
  final _text = TextEditingController();
  List<ChannelComment>? _comments;
  ChannelComment? _replyTo;

  ChannelsRepository get _repository => ref.read(channelsRepositoryProvider)!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() => _try(context, () async {
    final list = await _repository.comments(widget.channel.id, widget.post.id);
    if (mounted) setState(() => _comments = list);
  });

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    await _try(context, () async {
      final list = await _repository.comment(
        widget.channel.id,
        widget.post.id,
        text,
        _replyTo?.id,
      );
      if (!mounted) return;
      _text.clear();
      setState(() {
        _comments = list;
        _replyTo = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final comments = _comments ?? const <ChannelComment>[];
    final byId = {for (final c in comments) c.id: c};
    String who(ChannelComment comment) => comment.mine
        ? l10n.me
        : comment.staff
        ? widget.channel.name
        : l10n.channelFollower;
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.channelComments),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(Spacing.m),
                  child: Text(
                    widget.post.text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Divider(),
                for (final comment in comments)
                  SwipeToReply(
                    onReply: widget.channel.role == null
                        ? null
                        : () => setState(() => _replyTo = comment),
                    child: ListTile(
                      title: Text(
                        who(comment),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (byId[comment.replyTo] case final quoted?)
                            Text(
                              '↪ ${who(quoted)} : ${quoted.text}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          Text(
                            comment.text,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                      onTap: widget.channel.role == null
                          ? null
                          : () => setState(() => _replyTo = comment),
                      trailing: comment.mine || widget.channel.runs
                          ? IconButton(
                              tooltip: l10n.delete,
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () async {
                                if (await _try(
                                  context,
                                  () => _repository.deleteComment(
                                    widget.channel.id,
                                    comment.id,
                                  ),
                                )) {
                                  await _load();
                                }
                              },
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
          if (widget.channel.role == null)
            Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Text(l10n.channelSubscribeToComment),
            )
          else
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_replyTo != null)
                      InputChip(
                        label: Text('↪ ${who(_replyTo!)}'),
                        onDeleted: () => setState(() => _replyTo = null),
                      ),
                    Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: TextField(
                            textCapitalization: TextCapitalization.sentences,
                            controller: _text,
                            maxLength: 1000,
                            minLines: 1,
                            maxLines: 4,
                            decoration: InputDecoration(
                              hintText: l10n.channelComment,
                              counterText: '',
                            ),
                          ),
                        ),
                        IconButton.filled(
                          tooltip: l10n.channelPublish,
                          icon: const Icon(Icons.send),
                          onPressed: _send,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
