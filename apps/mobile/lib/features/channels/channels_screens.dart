import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/empty_state.dart';
import '../../l10n/app_localizations.dart';
import '../account/failure_message.dart';
import '../auth/data/auth_repository.dart';
import '../browser/link_card.dart';
import '../browser/link_preview.dart';
import '../browser/link_text.dart';
import '../chats/presentation/chat_options.dart';
import '../settings/preferences.dart';
import 'channels_repository.dart';

Future<void> _push(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Runs a call and says why it failed. True when it went through.
Future<bool> _try(BuildContext context, Future<void> Function() call) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await call();
    return true;
  } on AuthFailure catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(failureMessage(l10n, error.reason))),
    );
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

class _ChannelTile extends StatelessWidget {
  const _ChannelTile(this.channel, this.onTap);

  final Channel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
      leading: Avatar(channel.name, photo: false, group: true),
      title: Row(
        spacing: 4,
        children: [
          Flexible(
            child: Text(
              channel.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          if (channel.verified)
            const Icon(Icons.verified, size: 16, color: Color(0xFF1D9BF0)),
          if (channel.muted) const Icon(Icons.volume_off, size: 14),
        ],
      ),
      subtitle: Text(
        [
          if (channel.handle != null) '@${channel.handle}',
          l10n.subscriberCount(channel.subscribers),
        ].join(' · '),
      ),
      trailing: channel.unread > 0 && !channel.muted
          ? Badge(largeSize: 20, label: Text('${channel.unread}'))
          : null,
      onTap: onTap,
    );
  }
}

/// The channels one runs or follows, with the ways to find more.
class ChannelsList extends ConsumerWidget {
  const ChannelsList({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, Widget screen) async {
    await _push(context, screen);
    ref.invalidate(myChannelsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final channels = ref.watch(myChannelsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(myChannelsProvider.future),
      child: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          ListTile(
            leading: const Icon(Icons.add_circle_outline),
            title: Text(l10n.createChannel),
            onTap: () => _open(context, ref, const NewChannelScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.travel_explore),
            title: Text(l10n.findChannels),
            onTap: () => _open(context, ref, const DiscoverScreen()),
          ),
          const Divider(),
          ...channels.when(
            skipLoadingOnReload: true,
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (error, _) => [
              Padding(
                padding: const EdgeInsets.all(Spacing.m),
                child: Text(
                  error is AuthFailure
                      ? failureMessage(l10n, error.reason)
                      : l10n.channelsFailed,
                  textAlign: TextAlign.center,
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(myChannelsProvider),
                  child: Text(l10n.retry),
                ),
              ),
            ],
            data: (list) => [
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Text(l10n.noChannels, textAlign: TextAlign.center),
                ),
              for (final channel in list)
                _ChannelTile(
                  channel,
                  () => _open(context, ref, ChannelScreen(channel.id)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class NewChannelScreen extends ConsumerStatefulWidget {
  const NewChannelScreen({super.key});

  @override
  ConsumerState<NewChannelScreen> createState() => _NewChannelState();
}

class _NewChannelState extends ConsumerState<NewChannelScreen> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  final _handle = TextEditingController();
  var _public = true;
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
    if (name.isEmpty ||
        (_public && !RegExp(r'^[a-z][a-z0-9_.]{2,29}$').hasMatch(handle))) {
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
        _public ? handle : null,
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => ChannelScreen(channel.id)),
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.status == 409
            ? l10n.channelHandleTaken
            : failureMessage(l10n, error.reason);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.createChannel),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.l),
        children: [
          TextField(
            controller: _name,
            maxLength: 60,
            decoration: InputDecoration(labelText: l10n.channelName),
          ),
          TextField(
            controller: _about,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(labelText: l10n.channelAbout),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.channelPublic),
            subtitle: Text(
              _public ? l10n.channelPublicHint : l10n.channelPrivateHint,
            ),
            value: _public,
            onChanged: (on) => setState(() => _public = on),
          ),
          if (_public)
            TextField(
              controller: _handle,
              maxLength: 30,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.channelHandle,
                prefixText: '@',
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Text(l10n.channelNotEncrypted),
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
            child: Text(l10n.createChannel),
          ),
        ],
      ),
    );
  }
}

/// Public channels by name, and private ones by their code.
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverState();
}

class _DiscoverState extends ConsumerState<DiscoverScreen> {
  final _query = TextEditingController();
  final _code = TextEditingController();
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
    _code.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final asked = _query.text;
    await _try(context, () async {
      final found =
          await ref.read(channelsRepositoryProvider)?.discover(asked) ??
          const <Channel>[];
      if (mounted && asked == _query.text) setState(() => _found = found);
    });
  }

  Future<void> _join() async {
    final repository = ref.read(channelsRepositoryProvider);
    final code = _code.text.trim();
    if (repository == null || code.isEmpty) return;
    Channel? joined;
    await _try(context, () async => joined = await repository.join(code));
    if (joined != null && mounted) {
      await _push(context, ChannelScreen(joined!.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.findChannels),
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
          Row(
            spacing: Spacing.s,
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: l10n.channelCode),
                ),
              ),
              TextButton(onPressed: _join, child: Text(l10n.channelJoin)),
            ],
          ),
          const SizedBox(height: Spacing.s),
          if (_found != null && _found!.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Spacing.l),
              child: Text(l10n.noChannelFound, textAlign: TextAlign.center),
            ),
          for (final channel in _found ?? const <Channel>[])
            _ChannelTile(
              channel,
              () => _push(context, ChannelScreen(channel.id)),
            ),
        ],
      ),
    );
  }
}

class ChannelScreen extends ConsumerStatefulWidget {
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
  var _more = false;
  var _busy = false;
  var _signed = false;
  var _comments = true;
  DateTime? _at;
  String? _failed;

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

  Future<void> _load() async {
    try {
      final channel = await _repository.read(widget.id);
      final (posts, more) = await _repository.posts(widget.id);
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

  Future<void> _publish() async {
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final done = await _do(
      () => _repository.publish(
        widget.id,
        text,
        signed: _signed,
        comments: _comments,
        at: _at,
      ),
    );
    if (!mounted) return;
    if (done) {
      _text.clear();
      _at = null;
    }
    setState(() => _busy = false);
  }

  Future<void> _schedule() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null || !mounted) return;
    setState(
      () =>
          _at = DateTime(day.year, day.month, day.day, time.hour, time.minute),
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
        content: TextField(controller: field, maxLines: 6, maxLength: 4000),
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

  Future<void> _actions(ChannelPost post) async {
    final l10n = AppLocalizations.of(context);
    final channel = _channel!;
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheet) {
        Widget item(String id, IconData icon, String label) => ListTile(
          leading: Icon(icon),
          title: Text(label),
          onTap: () => Navigator.pop(sheet, id),
        );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (channel.forwardingAllowed || channel.runs) ...[
                item('copy', Icons.copy, l10n.copy),
                item('share', Icons.ios_share, l10n.share),
              ],
              if (channel.runs) ...[
                item('edit', Icons.edit_outlined, l10n.channelEdit),
                item(
                  'pin',
                  Icons.push_pin_outlined,
                  post.pinned ? l10n.unpin : l10n.pin,
                ),
                item('delete', Icons.delete_outline, l10n.delete),
              ] else
                item('report', Icons.flag_outlined, l10n.channelReport),
            ],
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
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
      case 'delete':
        if (await confirm(
          context,
          l10n.delete,
          l10n.channelDeletePost,
          l10n.delete,
        )) {
          await _do(() => _repository.deletePost(widget.id, post.id));
        }
      case 'report':
        await _report(post.id);
    }
  }

  Widget _post(ChannelPost post) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final channel = _channel!;
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    final time = MaterialLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 6,
              children: [
                if (post.pinned) const Icon(Icons.push_pin, size: 14),
                Expanded(
                  child: Text(
                    [
                      time.formatShortDate(post.publishAt),
                      time.formatTimeOfDay(
                        TimeOfDay.fromDateTime(post.publishAt),
                      ),
                      ?post.author,
                      if (post.edited) l10n.channelEdited,
                      if (post.scheduled) l10n.channelScheduled,
                    ].join(' · '),
                    style: small,
                  ),
                ),
                IconButton(
                  tooltip: l10n.channelPostMenu,
                  icon: const Icon(Icons.more_vert, size: 18),
                  onPressed: () => _actions(post),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [LinkText(post.text), _Preview(post.text)],
              ),
            ),
            if (channel.reactionsEnabled && !post.scheduled)
              Wrap(
                spacing: 4,
                children: [
                  for (final (emoji, count) in post.reactions)
                    ChoiceChip(
                      label: Text('$emoji $count'),
                      selected: post.myReaction == emoji,
                      showCheckmark: false,
                      onSelected: (_) => _react(post, emoji),
                    ),
                  PopupMenuButton<String>(
                    tooltip: l10n.channelAddReaction,
                    icon: const Icon(Icons.add_reaction_outlined, size: 20),
                    onSelected: (emoji) => _react(post, emoji),
                    itemBuilder: (context) => [
                      for (final emoji in channelReactions)
                        PopupMenuItem(value: emoji, child: Text(emoji)),
                    ],
                  ),
                ],
              ),
            Row(
              spacing: 6,
              children: [
                Icon(Icons.visibility_outlined, size: 14, color: small.color),
                Text('${post.views}', style: small),
                const Spacer(),
                if (post.commentsEnabled && !post.scheduled)
                  TextButton.icon(
                    icon: const Icon(Icons.mode_comment_outlined, size: 16),
                    label: Text(l10n.channelCommentCount(post.comments)),
                    onPressed: () async {
                      await _push(context, CommentsScreen(channel, post));
                      if (mounted) await _load();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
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
            Wrap(
              spacing: 6,
              children: [
                FilterChip(
                  label: Text(l10n.channelSign),
                  selected: _signed,
                  onSelected: (on) => setState(() => _signed = on),
                ),
                if (_channel!.commentsEnabled)
                  FilterChip(
                    label: Text(l10n.channelAllowComments),
                    selected: _comments,
                    onSelected: (on) => setState(() => _comments = on),
                  ),
                InputChip(
                  avatar: const Icon(Icons.schedule, size: 16),
                  label: Text(
                    _at == null
                        ? l10n.channelSchedule
                        : '${MaterialLocalizations.of(context).formatShortDate(_at!)} '
                              '${TimeOfDay.fromDateTime(_at!).format(context)}',
                  ),
                  onPressed: _schedule,
                  onDeleted: _at == null
                      ? null
                      : () => setState(() => _at = null),
                ),
              ],
            ),
            Row(
              spacing: 6,
              children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 4000,
                    decoration: InputDecoration(
                      hintText: l10n.channelWrite,
                      counterText: '',
                    ),
                  ),
                ),
                IconButton.filled(
                  tooltip: l10n.channelPublish,
                  icon: const Icon(Icons.send),
                  onPressed: _busy ? null : _publish,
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
    return BrandScaffold(
      leading: const BackButton(),
      title: GestureDetector(
        onTap: channel == null ? null : _info,
        child: Text(channel?.name ?? '', overflow: TextOverflow.ellipsis),
      ),
      actions: [
        if (channel != null)
          IconButton(
            tooltip: l10n.channelInfo,
            icon: const Icon(Icons.info_outline),
            onPressed: _info,
          ),
      ],
      body: _failed != null
          ? EmptyState(icon: Icons.campaign_outlined, title: _failed!, body: '')
          : channel == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    '${l10n.subscriberCount(channel.subscribers)} · '
                    '${l10n.channelNotEncryptedShort}',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      children: [
                        if (_posts.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(Spacing.xl),
                            child: Text(
                              l10n.channelNoPost,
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
                if (channel.runs)
                  _composer()
                else if (channel.role == null)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () =>
                              _do(() => _repository.subscribe(widget.id)),
                          child: Text(l10n.channelSubscribe),
                        ),
                      ),
                    ),
                  ),
              ],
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

/// The preview of the first link, fetched by the reader's phone.
class _Preview extends ConsumerStatefulWidget {
  const _Preview(this.text);

  final String text;

  @override
  ConsumerState<_Preview> createState() => _PreviewState();
}

class _PreviewState extends ConsumerState<_Preview> {
  late final Future<LinkPreview?> _preview =
      ref.read(preferencesProvider).linkPreviews
      ? previewFor(widget.text)
      : Future.value();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _preview,
    builder: (context, snapshot) => snapshot.data == null
        ? const SizedBox.shrink()
        : LinkCard(snapshot.data!),
  );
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

  ChannelsRepository get _repository => ref.read(channelsRepositoryProvider)!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => _try(context, () async {
    final channel = await _repository.read(widget.id);
    if (mounted) setState(() => _channel = channel);
  });

  Future<void> _do(Future<void> Function() call) async {
    if (await _try(context, call) && mounted) await _load();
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
            labelText: l10n.channelAdminUsername,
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final channel = _channel;
    final owner = channel?.role == 'owner';
    Widget option(String label, bool value, String key) => SwitchListTile(
      title: Text(label),
      value: value,
      onChanged: (on) => _do(() => _repository.update(widget.id, {key: on})),
    );
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.channelInfo),
      body: channel == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: Spacing.l),
              children: [
                const SizedBox(height: Spacing.m),
                Center(child: Avatar(channel.name, photo: false, group: true)),
                ListTile(
                  title: Text(channel.name, textAlign: TextAlign.center),
                  subtitle: Text(
                    [
                      if (channel.handle != null) '@${channel.handle}',
                      l10n.subscriberCount(channel.subscribers),
                    ].join(' · '),
                    textAlign: TextAlign.center,
                  ),
                ),
                if (channel.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: LinkText(channel.description),
                  ),
                Card(
                  margin: const EdgeInsets.all(Spacing.m),
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.m),
                    child: Text(l10n.channelNotEncrypted),
                  ),
                ),
                if (channel.handle == null && channel.inviteCode != null) ...[
                  ListTile(
                    leading: const Icon(Icons.key),
                    title: Text(l10n.channelCode),
                    subtitle: SelectableText(channel.inviteCode!),
                    trailing: IconButton(
                      tooltip: l10n.share,
                      icon: const Icon(Icons.ios_share),
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(
                          text: l10n.channelInvite(
                            channel.name,
                            channel.inviteCode!,
                          ),
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.autorenew),
                    title: Text(l10n.channelNewCode),
                    subtitle: Text(l10n.channelNewCodeHint),
                    onTap: () => _do(() => _repository.renewCode(widget.id)),
                  ),
                ],
                if (channel.role != null)
                  SwitchListTile(
                    title: Text(l10n.channelMute),
                    value: channel.muted,
                    onChanged: (on) =>
                        _do(() => _repository.mute(widget.id, on)),
                  ),
                if (owner) ...[
                  const Divider(),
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
                  ListTile(
                    leading: const Icon(Icons.admin_panel_settings_outlined),
                    title: Text(l10n.channelAdmins),
                    onTap: _admin,
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_forever_outlined),
                    title: Text(l10n.channelDelete),
                    onTap: () async {
                      if (await confirm(
                        context,
                        l10n.channelDelete,
                        l10n.channelDeleteQuestion,
                        l10n.delete,
                      )) {
                        await _leave(() => _repository.remove(widget.id));
                      }
                    },
                  ),
                ] else if (channel.role != null)
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: Text(l10n.channelUnsubscribe),
                    onTap: () =>
                        _leave(() => _repository.unsubscribe(widget.id)),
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
                  ListTile(
                    title: Text(
                      '${comment.author} · @${comment.username}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (byId[comment.replyTo] case final quoted?)
                          Text(
                            '↪ ${quoted.author} : ${quoted.text}',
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
                        label: Text('↪ ${_replyTo!.author}'),
                        onDeleted: () => setState(() => _replyTo = null),
                      ),
                    Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: TextField(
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
