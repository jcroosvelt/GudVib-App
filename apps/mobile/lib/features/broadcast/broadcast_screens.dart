import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/wallpaper.dart';
import '../../demo/demo_data.dart';
import '../../l10n/app_localizations.dart';
import '../account/avatars.dart';
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../chats/data/voice_recorder.dart';
import '../chats/presentation/composer_bar.dart';
import '../chats/presentation/conversation_parts.dart';
import '../chats/presentation/emoji_panel.dart';
import '../contacts/presentation/my_contacts_screen.dart';
import '../media/data/media_models.dart';
import '../media/presentation/pick_media.dart';
import '../scheduled/schedule_ui.dart';
import '../scheduled/scheduled.dart';
import '../settings/preferences.dart';
import 'broadcasts.dart';

const _name = 'Broadcast';

void _push(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

/// A list in "Discussions", among the conversations.
class BroadcastTile extends StatelessWidget {
  const BroadcastTile(this.list, {super.key});

  final Broadcast list;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);
    final last = list.sent.lastOrNull;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.m),
      minVerticalPadding: 10,
      horizontalTitleGap: 12,
      leading: const _Megaphone(radius: 28),
      title: Text(
        list.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
      subtitle: Text(
        last?.text ?? l10n.memberCount(list.members.length),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
      trailing: last == null
          ? null
          : Text(
              DateUtils.isSameDay(last.at, DateTime.now())
                  ? dates.formatTimeOfDay(TimeOfDay.fromDateTime(last.at))
                  : dates.formatShortMonthDay(last.at),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
      onTap: () => _push(context, BroadcastChat(list.id)),
    );
  }
}

/// What a list is shown with, unlike the face of a person.
class _Megaphone extends StatelessWidget {
  const _Megaphone({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.tertiary],
        ),
      ),
      child: Icon(Icons.campaign, color: scheme.onPrimary, size: radius),
    );
  }
}

class NewBroadcast extends ConsumerStatefulWidget {
  const NewBroadcast({super.key});

  @override
  ConsumerState<NewBroadcast> createState() => _NewBroadcastState();
}

class _NewBroadcastState extends ConsumerState<NewBroadcast> {
  final _title = TextEditingController();
  final _chosen = <String>{};

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _title.text.trim();
    final navigator = Navigator.of(context);
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    await ref
        .read(broadcastsProvider.notifier)
        .save(
          Broadcast(
            id: id,
            name: title.isEmpty ? _name : title,
            members: _chosen.toList(),
          ),
        );
    // Straight to writing, as with a new conversation.
    await navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => BroadcastChat(id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final contacts = ref.watch(contactsProvider);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.broadcastNew),
      floatingActionButton: _chosen.isEmpty
          ? null
          : FloatingActionButton(
              tooltip: l10n.broadcastNew,
              onPressed: _create,
              child: const Icon(Icons.check),
            ),
      body: ListView(
        padding: const EdgeInsets.only(top: Spacing.m, bottom: 88),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            child: TextField(
              textCapitalization: TextCapitalization.sentences,
              controller: _title,
              maxLength: 40,
              decoration: InputDecoration(
                labelText: l10n.broadcastName,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            child: Text('${_chosen.length} / $maxBroadcast'),
          ),
          ...contacts.when(
            data: (list) => [
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Text(l10n.contactsEmpty, textAlign: TextAlign.center),
                ),
              for (final contact in list)
                CheckboxListTile(
                  value: _chosen.contains(contact.username),
                  secondary: PersonAvatar(
                    contact.username,
                    contact.displayName,
                  ),
                  title: Text(contact.displayName),
                  subtitle: Text('@${contact.username}'),
                  onChanged: (on) => setState(() {
                    if (on != true) {
                      _chosen.remove(contact.username);
                    } else if (_chosen.length < maxBroadcast) {
                      _chosen.add(contact.username);
                    }
                  }),
                ),
            ],
            error: (_, _) => [
              TextButton(
                onPressed: () => ref.invalidate(contactsProvider),
                child: Text(l10n.retry),
              ),
            ],
            loading: () => const [Center(child: CircularProgressIndicator())],
          ),
        ],
      ),
    );
  }
}

/// Writing to a list: the screen of a conversation.
class BroadcastChat extends ConsumerStatefulWidget {
  const BroadcastChat(this.id, {super.key});

  final String id;

  @override
  ConsumerState<BroadcastChat> createState() => _BroadcastChatState();
}

class _BroadcastChatState extends ConsumerState<BroadcastChat> {
  final _input = TextEditingController();
  final _writing = FocusNode();
  var _emoji = false;
  var _sending = false;
  VoiceRecorder? _recorder;
  Timer? _tick;

  /// Seconds recorded so far, null when not recording.
  int? _recording;

  /// What leaves, one after the other.
  Future<void> _queue = Future.value();

  @override
  void dispose() {
    _tick?.cancel();
    _recorder?.dispose();
    _input.dispose();
    _writing.dispose();
    super.dispose();
  }

  Broadcast? get _list =>
      ref.read(broadcastsProvider).where((b) => b.id == widget.id).firstOrNull;

  /// Gives each person their copy, then keeps what was sent.
  Future<void> _spread(
    String text,
    Future<void> Function(ChatsController chats, String chatId) send,
  ) {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final chats = ref.read(chatsProvider.notifier);
    final lists = ref.read(broadcastsProvider.notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    final list = _list;
    if (list == null) return _queue;
    if (ref.read(chatsProvider).messaging == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.encryptionUnavailable)),
      );
      return _queue;
    }
    setState(() => _sending = true);
    return _queue = _queue.then((_) async {
      final copies = <(String, String)>[];
      for (final username in list.members) {
        try {
          final chatId = await chats.open(username);
          await send(chats, chatId);
          final message = container
              .read(chatsProvider)
              .byId(chatId)
              ?.messages
              .where((m) => m.mine)
              .lastOrNull;
          if (message != null) copies.add((chatId, message.id));
        } catch (_) {
          // One person out of reach does not stop the others.
        }
      }
      // The list as it is now, something else may have left meanwhile.
      final now = container
          .read(broadcastsProvider)
          .where((b) => b.id == list.id)
          .firstOrNull;
      if (copies.isNotEmpty && now != null) {
        await lists.save(
          now.adding(
            BroadcastSent(text: text, at: DateTime.now(), copies: copies),
          ),
        );
      }
      if (copies.length < list.members.length) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              l10n.broadcastSent(copies.length, list.members.length),
            ),
          ),
        );
      }
      if (mounted) setState(() => _sending = false);
    });
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    unawaited(_spread(text, (chats, chatId) => chats.send(chatId, text)));
  }

  /// Keeps it for its hour, a send of the server taking 500 people at most.
  Future<bool> _keep(
    Schedule schedule, {
    String text = '',
    List<MediaDraft> media = const [],
    Voice? voice,
  }) async {
    final l10n = AppLocalizations.of(context);
    final list = _list;
    if (list == null) return false;
    final lists = ref.read(broadcastsProvider.notifier);
    final ids = <String>[];
    for (var from = 0; from < list.members.length; from += 500) {
      if (!mounted) return false;
      final kept = await keepForLater(
        context,
        ScheduledKind.broadcast,
        list.id,
        schedule,
        text: text,
        media: media,
        voice: voice,
        options: {'members': list.members.skip(from).take(500).toList()},
        onKept: ids.add,
      );
      if (!kept) return false;
    }
    final now = _list;
    if (ids.isNotEmpty && now != null) {
      await lists.save(
        now.adding(
          BroadcastSent(
            text: text.isNotEmpty
                ? text
                : voice != null
                ? l10n.voiceMessage
                : l10n.attachment,
            at: schedule.at,
            scheduled: ids.first,
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _sendLater() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final schedule = await pickSchedule(context);
    if (schedule == null || !mounted) return;
    if (await _keep(schedule, text: text) && mounted) _input.clear();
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

  Future<Voice?> _stop() async {
    _tick?.cancel();
    final voice = await _recorder?.stop();
    if (mounted) setState(() => _recording = null);
    return voice;
  }

  Future<void> _cancelRecording() async {
    _tick?.cancel();
    setState(() => _recording = null);
    await _recorder?.cancel();
  }

  Future<void> _sendRecording() async {
    final label = AppLocalizations.of(context).voiceMessage;
    final voice = await _stop();
    if (voice == null || !mounted) return;
    await _spread(label, (chats, chatId) => chats.sendVoice(chatId, voice));
  }

  Future<void> _sendRecordingLater() async {
    final schedule = await pickSchedule(context);
    if (schedule == null || !mounted) return;
    final voice = await _stop();
    if (voice == null || !mounted) return;
    await _keep(schedule, voice: voice);
  }

  Future<void> _attach() async {
    final label = AppLocalizations.of(context).attachment;
    void leave(ComposedMedia media) => unawaited(
      _spread(
        media.caption.isEmpty ? label : media.caption,
        (chats, chatId) =>
            chats.sendMedia(chatId, media.draft, caption: media.caption),
      ),
    );
    final picked = await composeMedia(
      context,
      schedulable: true,
      onEach: leave,
      onScheduled: (drafts, caption, schedule) =>
          _keep(schedule, text: caption, media: drafts),
    );
    if (picked == null || !mounted) return;
    if (picked.schedule case final schedule?) {
      await _keep(schedule, text: picked.caption, media: [picked.draft]);
      return;
    }
    leave(picked);
  }

  void _insert(String emoji) {
    final value = _input.value;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _input.value = TextEditingValue(
      text: value.text.replaceRange(at.start, at.end, emoji),
      selection: TextSelection.collapsed(offset: at.start + emoji.length),
    );
  }

  void _backspace() {
    final characters = _input.text.characters;
    if (characters.isEmpty) return;
    final text = characters.skipLast(1).toString();
    _input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// The bubble of one send, with what became of its copies.
  Widget? _bubble(BroadcastSent sent, List<Conversation> chats) {
    final times = MaterialLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    final copies = <ChatMessage>[];
    if (sent.scheduled case final id?) {
      for (final chat in chats) {
        copies.addAll(
          chat.messages.where((m) => m.mine && m.id.startsWith('$id-')),
        );
      }
      // Not left yet, or taken back.
      if (copies.isEmpty) return null;
    } else {
      final byId = {for (final chat in chats) chat.id: chat};
      for (final (chatId, messageId) in sent.copies) {
        final message = byId[chatId]?.message(messageId);
        if (message != null) copies.add(message);
      }
    }
    final read = copies.where((m) => m.status >= ChatMessage.read).length;
    final thumb = copies.firstOrNull?.media?.thumbBytes;
    return Bubble(
      DemoMessage(
        sent.text,
        '${times.formatShortMonthDay(sent.at)} '
        '${times.formatTimeOfDay(TimeOfDay.fromDateTime(sent.at))}',
        mine: true,
      ),
      received:
          copies.isNotEmpty &&
          copies.every((m) => m.status >= ChatMessage.delivered),
      seen: copies.isNotEmpty && read == copies.length,
      waiting: copies.any((m) => m.waiting),
      views: read,
      textScale: prefs.messageScale,
      style: prefs.bubbleStyle,
      corners: prefs.bubbleCorners.toDouble(),
      plain: thumb != null,
      child: thumb == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    thumb,
                    width: 220,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
                Text(sent.text),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final list = ref
        .watch(broadcastsProvider)
        .where((b) => b.id == widget.id)
        .firstOrNull;
    if (list == null) return const Scaffold();
    final chats = ref.watch(chatsProvider).conversations;
    final prefs = ref.watch(preferencesProvider);
    final bubbles = [
      for (final sent in list.sent.reversed) ?_bubble(sent, chats),
    ];
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        titleSpacing: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          spacing: 10,
          children: [
            const _Megaphone(radius: 22),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    list.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    l10n.memberCount(list.members.length),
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
        actions: [
          IconButton(
            tooltip: l10n.deleteForMe,
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              final lists = ref.read(broadcastsProvider.notifier);
              Navigator.pop(context);
              lists.remove(list.id);
            },
          ),
        ],
      ),
      body: Wallpaper(
        chat: list.id,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  reverse: true,
                  padding: const EdgeInsets.all(14),
                  children: [
                    ...bubbles,
                    // Above the oldest, what a list does.
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(Spacing.m),
                        child: Text(
                          l10n.broadcastHint,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ScheduledBar(ScheduledKind.broadcast, list.id),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: _recording != null
                    ? RecordingBar(
                        seconds: _recording!,
                        sending: _sending,
                        onCancel: _cancelRecording,
                        onSend: _sendRecording,
                        onSendLater: _sendRecordingLater,
                      )
                    : ComposerBar(
                        controller: _input,
                        focusNode: _writing,
                        enterSends: prefs.enterSends,
                        sending: _sending,
                        onEmoji: () {
                          FocusScope.of(context).unfocus();
                          setState(() => _emoji = !_emoji);
                        },
                        onTapField: () {
                          if (_emoji) setState(() => _emoji = false);
                        },
                        onAttach: _attach,
                        onSend: _send,
                        onSendLater: _sendLater,
                        onRecord: _record,
                      ),
              ),
              if (_emoji)
                SizedBox(
                  height: MediaQuery.viewInsetsOf(context).bottom > 0
                      ? 200
                      : 300,
                  child: EmojiPanel(onPick: _insert, onBackspace: _backspace),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
