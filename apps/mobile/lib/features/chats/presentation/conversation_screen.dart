import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../notifications/data/phone_notices.dart';
import '../../../app/router.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../core/widgets/moving_text.dart';
import '../../../core/widgets/secure_screen.dart';
import '../../../core/widgets/swipe_to_reply.dart';
import '../../../core/widgets/wallpaper.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../demo/demo_data.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/menu_item.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../../account/failure_message.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../settings/preferences.dart';
import '../../presence/presence.dart';
import '../../scheduled/schedule_ui.dart';
import '../../scheduled/scheduled.dart';
import '../../stories/data/status_models.dart';
import '../chats_controller.dart';
import '../data/chat_models.dart';
import '../data/messaging.dart';
import '../data/voice_recorder.dart';
import '../../../core/device/proximity.dart';
import 'chat_options.dart';
import 'chat_theme_sheet.dart';
import 'living_card_view.dart';
import 'message_selection.dart';
import 'capsule_view.dart';
import 'composer_bar.dart';
import 'conversation_parts.dart';
import 'encryption_notice.dart';
import 'forward_screen.dart';
import '../../calls/data/call_tone.dart';
import '../../calls/data/calls_repository.dart';
import '../../calls/presentation/call_screen.dart';
import '../../media/data/media_models.dart';
import '../../media/presentation/media_views.dart';
import '../../media/presentation/pick_media.dart';
import '../../outbox/outbox.dart';
import 'emoji_panel.dart';
import 'voice_player.dart';
import '../../people/data/device_people.dart';
import '../../people/presentation/place_map.dart';

/// A real, end-to-end encrypted conversation.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(clearNotices(widget.chatId, ['chat', 'reaction', 'pin', 'call']));
    WidgetsBinding.instance.addPostFrameCallback((_) => _recover());
    // A group may have changed since this device last looked.
    Future.microtask(() async {
      final chat = ref.read(chatsProvider).byId(widget.chatId);
      if (chat == null || !chat.isGroup || chat.left) return;
      try {
        await ref.read(chatsProvider.notifier).refreshGroup(chat.id);
      } on AuthFailure {
        // Shows what this device knows.
      }
    });
  }

  final _input = TextEditingController();
  var _sending = false;

  /// Done once the last written message has left or failed.
  var _emoji = false;

  /// Ids of the messages selected, and where on the screen the first one was
  /// held down, for the reactions.
  final _selected = <String>{};
  double? _heldAt;

  /// Id of the message being answered.
  String? _replyTo;
  final _writing = FocusNode();

  /// Id of the message being corrected.
  String? _editing;

  /// Null when not searching.
  String? _search;

  VoiceRecorder? _recorder;
  Timer? _tick;

  /// Seconds recorded so far; null when not recording.
  int? _recording;

  /// Set when recording stopped by itself at the longest length.
  Voice? _ready;

  /// Listening to the proximity sensor, to record at the ear.
  StreamSubscription<bool>? _ear;

  /// The recording under way was started at the ear.
  var _byEar = false;

  void _watchEar(bool wanted) {
    if (!wanted) {
      _ear?.cancel();
      _ear = null;
    } else {
      _ear ??= proximity().listen(_atEar);
    }
  }

  Future<void> _atEar(bool near) async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (near) {
      if (_recording == null &&
          _editing == null &&
          !_sending &&
          VoicePlayer.playing == 0 &&
          _input.text.trim().isEmpty) {
        _byEar = true;
        await _record();
      }
    } else if (_byEar && _recording != null && _ready == null) {
      _byEar = false;
      _tick?.cancel();
      // Kept, to be sent or thrown away with a look at the screen.
      final voice = await _recorder?.stop();
      if (!mounted) return;
      setState(() {
        _ready = voice;
        if (voice == null) _recording = null;
      });
    }
  }

  @override
  void dispose() {
    _ear?.cancel();
    _input.dispose();
    _writing.dispose();
    _tick?.cancel();
    _recorder?.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final editing = _editing;
    if (editing != null) {
      return _deliver(() async {
        await ref
            .read(chatsProvider.notifier)
            .correct(widget.chatId, editing, text);
        if (mounted) _stopEditing();
      });
    }
    // Taken at once, network or not: the next message can be written while
    // this one leaves, one after the other.
    final replyTo = _replyTo;
    final job = Job(
      kind: JobKind.chat,
      target: widget.chatId,
      text: text,
      replyTo: replyTo,
    );
    _input.clear();
    setState(() => _replyTo = null);
    // What is refused comes back to the field, so that nothing is lost.
    if (!await _post(job) && mounted) {
      _input.text = [text, if (_input.text.isNotEmpty) _input.text].join('\n');
      setState(() => _replyTo ??= replyTo);
    }
  }

  /// Hands [job] to what sends. False, saying why, when it is refused.
  Future<bool> _post(Job job) {
    final outbox = ref.read(outboxProvider.notifier);
    return _attempt(() async {
      final refused = await outbox.submit(job);
      if (refused != null) throw refused;
    });
  }

  /// A long press on send: what is written leaves at the chosen hour.
  Future<void> _sendLater() async {
    final text = _input.text.trim();
    if (text.isEmpty || _editing != null) return;
    final schedule = await pickSchedule(context);
    if (schedule == null || !mounted) return;
    if (await keepForLater(
          context,
          ScheduledKind.chat,
          widget.chatId,
          schedule,
          text: text,
        ) &&
        mounted) {
      _input.clear();
      setState(() => _replyTo = null);
    }
  }

  Future<void> _sendRecordingLater() async {
    final schedule = await pickSchedule(context);
    if (schedule == null || !mounted) return;
    _tick?.cancel();
    final voice = _ready ?? await _recorder?.stop();
    if (!mounted || voice == null) return;
    _ready = voice;
    if (await keepForLater(
          context,
          ScheduledKind.chat,
          widget.chatId,
          schedule,
          voice: voice,
        ) &&
        mounted) {
      setState(() {
        _recording = null;
        _ready = null;
      });
    }
  }

  void _stopEditing() {
    _input.clear();
    setState(() => _editing = null);
  }

  /// The photos and videos of the conversation, for the viewer.
  List<ViewerItem> _gallery(Conversation chat, Preferences prefs) {
    final messaging = ref.read(chatsProvider).messaging;
    if (messaging == null) return const [];
    return [
      for (final m in chat.messages)
        if (m.media case final media? when !media.file && !m.deleted)
          (
            media: media,
            load: () => messaging.mediaBytes(media),
            caption: m.text == media.label ? '' : m.text,
            source: media.video && prefs.streamVideos
                ? () => messaging.mediaSource(media)
                : null,
          ),
    ];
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

  Future<void> _cancelRecording() async {
    _tick?.cancel();
    setState(() => _recording = null);
    _ready = null;
    await _recorder?.cancel();
  }

  Future<void> _sendRecording() async {
    _tick?.cancel();
    final voice = _ready ?? await _recorder?.stop();
    if (!mounted) return;
    if (voice == null) {
      setState(() => _recording = null);
      return;
    }
    // The bar closes at once; the note leaves by itself.
    final replyTo = _replyTo;
    setState(() {
      _recording = null;
      _ready = null;
      _replyTo = null;
    });
    unawaited(playSendSound());
    final job = Job(
      kind: JobKind.chat,
      target: widget.chatId,
      voice: voice,
      replyTo: replyTo,
    );
    // Refused: the note is given back, to try again.
    if (!await _post(job) && mounted) {
      setState(() {
        _ready = voice;
        _recording = voice.seconds;
        _replyTo ??= replyTo;
      });
    }
  }

  Future<void> _attach() async {
    // Taken now: several keep leaving even if this conversation is closed.
    final outbox = ref.read(outboxProvider.notifier);
    final words = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final chatId = widget.chatId;
    final picked = await composeMedia(
      context,
      chatId: widget.chatId,
      schedulable: true,
      // Only a phone knows where it is.
      onPosition: ref.read(devicePeopleProvider) == null
          ? null
          : _sharePosition,
      onCard: _newCard,
      onCapsule: _newCapsule,
      onScheduled: (drafts, caption, schedule) => keepForLater(
        context,
        ScheduledKind.chat,
        widget.chatId,
        schedule,
        text: caption,
        media: drafts,
      ),
      onEach: (media) {
        final answering = _replyTo;
        if (answering != null && mounted) setState(() => _replyTo = null);
        unawaited(
          _attempt(
            () async {
              final refused = await outbox.submit(
                Job(
                  kind: JobKind.chat,
                  target: chatId,
                  text: media.caption,
                  media: media.draft,
                  replyTo: answering,
                ),
              );
              if (refused != null) throw refused;
            },
            words,
            messenger,
          ),
        );
      },
    );
    await _sendPicked(picked);
  }

  Future<void> _newCapsule() async {
    final capsule = await CapsuleEditor.open(context, widget.chatId);
    if (capsule == null || !mounted) return;
    await _deliver(
      () => ref
          .read(chatsProvider.notifier)
          .sendCapsule(
            widget.chatId,
            capsule.at,
            text: capsule.text,
            draft: capsule.draft,
          ),
    );
  }

  Future<void> _newCard() async {
    final card = await CardEditor.open(context);
    if (card == null || !mounted) return;
    await _deliver(
      () => ref
          .read(chatsProvider.notifier)
          .sendCard(widget.chatId, card, replyTo: _replyTo),
    );
  }

  /// Finds where the phone is, shows it, and sends it only if confirmed.
  Future<void> _sharePosition() async {
    final phone = ref.read(devicePeopleProvider);
    if (phone == null) return;
    final place = await PlacePicker.open(context, phone);
    if (place == null || !mounted) return;
    await _deliver(
      () => ref
          .read(chatsProvider.notifier)
          .sendPlace(widget.chatId, place, replyTo: _replyTo),
    );
  }

  /// A photo taken just before Android closed the application.
  Future<void> _recover() async {
    final store = ref.read(accountStoreProvider);
    try {
      if (await store.read(pendingCaptureKey) != widget.chatId) return;
      await store.delete(pendingCaptureKey);
    } on Exception {
      return;
    }
    if (!mounted) return;
    await _sendPicked(await recoverCapture(context));
  }

  Future<void> _sendPicked(ComposedMedia? picked) async {
    if (picked == null || !mounted) return;
    if (picked.schedule case final schedule?) {
      await keepForLater(
        context,
        ScheduledKind.chat,
        widget.chatId,
        schedule,
        text: picked.caption,
        media: [picked.draft],
      );
      return;
    }
    final replyTo = _replyTo;
    setState(() => _replyTo = null);
    await _post(
      Job(
        kind: JobKind.chat,
        target: widget.chatId,
        text: picked.caption,
        media: picked.draft,
        replyTo: replyTo,
      ),
    );
  }

  Future<void> _deliver(Future<void> Function() send) async {
    if (_sending) return;
    setState(() => _sending = true);
    final left = await _attempt(send);
    if (mounted) {
      setState(() {
        _sending = false;
        if (left) _replyTo = null;
      });
    }
  }

  /// Whether it left; if not, says why.
  Future<bool> _attempt(
    Future<void> Function() send, [
    AppLocalizations? words,
    ScaffoldMessengerState? through,
  ]) async {
    if (words == null && !mounted) return false;
    final l10n = words ?? AppLocalizations.of(context);
    final messenger = through ?? ScaffoldMessenger.of(context);
    void explain(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    try {
      await send();
      return true;
    } on ChatFailure catch (error) {
      explain(switch (error.problem) {
        ChatProblem.peerNotReady => l10n.peerNotReady,
        ChatProblem.notAMember => l10n.notAMember,
        ChatProblem.adminsOnly => l10n.adminsOnly,
      });
    } on AuthFailure catch (error) {
      explain(mediaFailureMessage(l10n, error));
    } on Exception {
      explain(l10n.messageNotSent);
    }
    return false;
  }

  Future<void> _edit(void Function(Conversation chat) change) =>
      ref.read(chatsProvider.notifier).edit(widget.chatId, change);

  /// Kept here at once, then shared, where one may write.
  Future<void> _pin(String id, bool on) async {
    await _edit((c) => c.message(id)?.pinned = on);
    if (!mounted) return;
    final chats = ref.read(chatsProvider);
    final chat = chats.byId(widget.chatId);
    final me = chats.messaging?.userId;
    if (chat == null || me == null || !chat.maySend(me)) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(chatsProvider.notifier).pin(widget.chatId, id, on);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.pinNotShared)));
    }
  }

  /// What has not left yet: shown as sent, with the clock.
  Widget _pendingBubble(Job job) {
    final l10n = AppLocalizations.of(context);
    final voice = job.voice;
    final message = ChatMessage(
      id: job.id,
      text: voice?.label ?? (job.text.isEmpty ? '📷' : job.text),
      sentAt: job.at,
      mine: true,
      voiceSeconds: voice?.seconds,
      waiting: true,
    );
    return GestureDetector(
      key: ValueKey(job.id),
      onTap: job.failed
          ? () => showModalBottomSheet<void>(
              context: context,
              builder: (sheet) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (label, icon, act) in [
                      (l10n.retry, Icons.refresh, true),
                      (l10n.delete, Icons.delete_outline, false),
                    ])
                      ListTile(
                        leading: Icon(icon),
                        title: Text(label),
                        onTap: () {
                          Navigator.pop(sheet);
                          final outbox = ref.read(outboxProvider.notifier);
                          act ? outbox.retry(job) : outbox.discard(job);
                        },
                      ),
                  ],
                ),
              ),
            )
          : null,
      child: Bubble(
        DemoMessage(
          voiceLine(l10n, message) ?? message.text,
          MaterialLocalizations.of(context)
              .formatTimeOfDay(TimeOfDay.fromDateTime(job.at)),
          mine: true,
        ),
        waiting: !job.failed,
        failed: job.failed,
        child: job.media?.thumb == null
            ? null
            : ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  job.media!.thumb!,
                  width: 200,
                  height: 200,
                  fit: BoxFit.cover,
                ),
              ),
      ),
    );
  }

  /// Writes an answer to the message [id], keyboard open.
  void _answer(String id) {
    _editing = null;
    setState(() {
      _replyTo = id;
      _emoji = false;
    });
    _writing.requestFocus();
  }

  /// Holding a message down selects it: what can be done takes the place of
  /// the title, and the reactions float over it.
  void _select(List<ChatMessage> row, [double? at]) {
    FocusScope.of(context).unfocus();
    setState(() {
      _emoji = false;
      _selected.addAll(row.map((m) => m.id));
      _heldAt = at;
    });
  }

  /// While selecting, a touch takes a message in or out.
  void _toggle(List<ChatMessage> row) => setState(() {
    final ids = row.map((m) => m.id);
    if (ids.every(_selected.contains)) {
      _selected.removeAll(ids);
    } else {
      _selected.addAll(ids);
    }
    _heldAt = null;
  });

  void _unselect() => setState(() {
    _selected.clear();
    _heldAt = null;
  });

  Future<void> _react(ChatMessage message, String emoji) {
    _unselect();
    // The same emoji again takes it back.
    return _deliver(
      () => ref
          .read(chatsProvider.notifier)
          .react(
            widget.chatId,
            message.id,
            message.myReaction == emoji ? '' : emoji,
          ),
    );
  }

  Future<void> _moreReactions(ChatMessage message) async {
    final emoji = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: 330,
          child: EmojiPanel(onPick: (emoji) => Navigator.pop(context, emoji)),
        ),
      ),
    );
    if (emoji == null || !mounted) return;
    await _react(message, emoji);
  }

  AppBar _selectionBar(List<ChatMessage> chosen) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final one = chosen.length == 1 ? chosen.single : null;
    final alive = chosen.every((m) => !m.deleted);
    final starred = chosen.every((m) => m.starred);
    final forwardable =
        alive && chosen.every((m) => m.call == null && m.capsule == null);
    return AppBar(
      toolbarHeight: 66,
      backgroundColor: scheme.secondaryContainer,
      foregroundColor: scheme.onSecondaryContainer,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: scheme.onSecondaryContainer),
      actionsIconTheme: IconThemeData(color: scheme.onSecondaryContainer),
      titleTextStyle: Theme.of(context).textTheme.titleLarge
          ?.copyWith(color: scheme.onSecondaryContainer),
      leading: IconButton(
        tooltip: l10n.close,
        icon: const Icon(Icons.arrow_back),
        onPressed: _unselect,
      ),
      title: Text('${chosen.length}'),
      actions: [
        if (one != null && alive)
          IconButton(
            tooltip: l10n.reply,
            icon: const Icon(Icons.reply),
            onPressed: () {
              _unselect();
              _answer(one.id);
            },
          ),
        if (alive)
          IconButton(
            tooltip: starred ? l10n.removeFavorite : l10n.addFavorite,
            icon: Icon(starred ? Icons.star : Icons.star_outline),
            onPressed: () async {
              final ids = {for (final m in chosen) m.id};
              _unselect();
              await _edit((chat) {
                for (final m in chat.messages) {
                  if (ids.contains(m.id)) m.starred = !starred;
                }
              });
            },
          ),
        IconButton(
          tooltip: l10n.deleteForMe,
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _delete(chosen),
        ),
        if (forwardable)
          IconButton(
            tooltip: l10n.forward,
            // The double arrow, pointing on.
            icon: Transform.flip(
              flipX: true,
              child: const Icon(Icons.reply_all),
            ),
            onPressed: () => _forward(chosen),
          ),
        if (alive)
          PopupMenuButton<String>(
            constraints: menuWidth,
            position: PopupMenuPosition.under,
            onSelected: (action) async {
              final messenger = ScaffoldMessenger.of(context);
              _unselect();
              switch (action) {
                case 'copy':
                  await Clipboard.setData(
                    ClipboardData(
                      text: chosen
                          .map((m) => m.place?.map.toString() ?? m.text)
                          .join('\n'),
                    ),
                  );
                  messenger.showSnackBar(SnackBar(content: Text(l10n.copied)));
                case 'edit':
                  _input.text = one!.text;
                  setState(() {
                    _editing = one.id;
                    _replyTo = null;
                  });
                case 'pin':
                  await _pin(one!.id, !one.pinned);
              }
            },
            itemBuilder: (context) => [
              menuItem('copy', l10n.copy),
              if (one != null && one.canEdit)
                menuItem('edit', l10n.editMessage),
              if (one != null)
                menuItem('pin', one.pinned ? l10n.unpin : l10n.pinMessage),
            ],
          ),
      ],
    );
  }

  Future<void> _delete(List<ChatMessage> chosen) async {
    final l10n = AppLocalizations.of(context);
    final forAll = chosen.every((m) => !m.deleted && m.canDeleteForAll);
    final choice = await _choose<String>(l10n.deleteSelected(chosen.length), [
      ('me', l10n.deleteForMe, const Icon(Icons.delete_outline)),
      if (forAll) ('all', l10n.deleteForAll, const Icon(Icons.delete_forever)),
    ]);
    if (choice == null || !mounted) return;
    _unselect();
    if (choice == 'all') {
      final chats = ref.read(chatsProvider.notifier);
      await _deliver(() async {
        for (final message in chosen) {
          await chats.deleteForAll(widget.chatId, message.id);
        }
      });
    } else {
      final ids = {for (final m in chosen) m.id};
      await _edit(
        (chat) => chat.messages.removeWhere((m) => ids.contains(m.id)),
      );
    }
  }

  /// To several conversations at once, and to my status.
  Future<void> _forward(List<ChatMessage> chosen) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final chats = ref.read(chatsProvider.notifier);
    final state = ref.read(chatsProvider);
    final messaging = state.messaging;
    final mine = messaging?.userId ?? '';
    final to = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<ForwardTo>(
        builder: (_) => ForwardScreen(
          chats: [
            for (final chat in state.conversations)
              if (chat.id != widget.chatId && chat.maySend(mine)) chat,
          ],
          statusAllowed: chosen.every(
            (m) =>
                m.card == null && m.place == null && !(m.media?.file ?? false),
          ),
          audience: switch (ref.read(preferencesProvider).statusAudience) {
            StatusAudience.contacts => l10n.myContacts,
            StatusAudience.except => l10n.contactsExcept,
            StatusAudience.only => l10n.onlyThese,
            StatusAudience.nobody => l10n.audienceNobody,
          },
        ),
      ),
    );
    if (to == null || !mounted) return;
    _unselect();
    await _deliver(() async {
      var complete = true;
      for (final id in to.chats) {
        for (final message in chosen) {
          complete =
              await chats.forward(widget.chatId, message, id) && complete;
        }
      }
      var waits = false;
      if (to.status) {
        for (final message in chosen) {
          final int reached;
          if (message.voiceSeconds != null) {
            final voice = await messaging?.voice(message);
            if (voice == null) {
              complete = false;
              continue;
            }
            reached = await chats.publishStatus(voice: voice);
          } else if (message.media case final media?) {
            final bytes = await messaging?.mediaBytes(media);
            if (bytes == null) {
              complete = false;
              continue;
            }
            reached = await chats.publishStatus(
              media: MediaDraft(
                bytes: bytes,
                mime: media.mime,
                width: media.width,
                height: media.height,
                seconds: media.seconds,
                thumb: media.thumbBytes,
              ),
              text: message.text == media.label ? '' : message.text,
            );
          } else {
            final text = message.text.characters;
            reached = await chats.publishStatus(
              text: text.length > maxStatusText
                  ? '${text.take(maxStatusText - 1)}…'
                  : message.text,
            );
          }
          waits = waits || reached < 0;
        }
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            !complete
                ? l10n.mediaGone
                : waits
                ? l10n.statusWaits
                : l10n.forwarded,
          ),
        ),
      );
    });
  }

  Future<T?> _choose<T>(String title, List<(T, String, Widget?)> options) =>
      showDialog<T>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(title),
          children: [
            if (options.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Spacing.l),
                child: Text(AppLocalizations.of(context).nothingFound),
              ),
            for (final (value, label, leading) in options)
              ListTile(
                leading: leading,
                title: Text(label),
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      );

  Future<void> _option(String option, Conversation chat) async {
    final l10n = AppLocalizations.of(context);
    switch (option) {
      case 'search':
        setState(() => _search = '');
      case 'timer':
        final seconds = await _choose<int>(l10n.disappearing, [
          for (final value in chatTimers)
            (
              value,
              timerLabel(l10n, value),
              Icon(
                value == chat.timer
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
            ),
        ]);
        if (seconds != null) {
          await ref.read(chatsProvider.notifier).setTimer(chat.id, seconds);
        }
      case 'theme':
        await showModalBottomSheet<void>(
          context: context,
          useRootNavigator: true,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (_) => ChatThemeSheet(chat.id),
        );
      case 'pin':
        await _edit((c) => c.pinned = !chat.pinned);
      case 'archive':
        await _edit((c) => c.archived = !chat.archived);
      case 'export':
        await exportChat(context, chat);
      case 'clear':
        if (await confirm(
          context,
          l10n.clearChat,
          l10n.clearChatQuestion,
          l10n.clearChat,
        )) {
          await _edit((c) {
            c.messages.clear();
            c.unread = 0;
          });
        }
    }
  }

  /// Writes an emoji where the cursor is.
  void _insert(String emoji) {
    final value = _input.value;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    _input.value = TextEditingValue(
      text: value.text.replaceRange(at.start, at.end, emoji),
      selection: TextSelection.collapsed(offset: at.start + emoji.length),
    );
    // An emoji alone is writing too.
    unawaited(ref.read(chatsProvider.notifier).writing(widget.chatId));
  }

  /// Takes away the character before the cursor, a whole emoji at once.
  void _backspace() {
    final value = _input.value;
    final at = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    var start = at.start;
    if (at.isCollapsed) {
      final before = value.text.substring(0, at.start);
      start = before.characters.skipLast(1).toString().length;
    }
    _input.value = TextEditingValue(
      text: value.text.replaceRange(start, at.end, ''),
      selection: TextSelection.collapsed(offset: start),
    );
  }

  @override
  Widget build(BuildContext context) => SecureScreen(
    block: ref.watch(chatsProvider).byId(widget.chatId)?.noCapture ?? false,
    // Going back first leaves the selection.
    child: PopScope(
      canPop: _selected.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _unselect();
      },
      child: _page(context),
    ),
  );

  Widget _page(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final chat = ref.watch(chatsProvider).byId(widget.chatId);
    if (chat == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (chat.unread > 0) {
      Future.microtask(
        () => ref.read(chatsProvider.notifier).markRead(chat.id),
      );
    }
    final dates = MaterialLocalizations.of(context);
    final search = _search;
    final shown = search == null || search.isEmpty
        ? chat.messages
        : chat.messages
              .where((m) => m.text.toLowerCase().contains(search.toLowerCase()))
              .toList();
    final pinned = chat.messages.where((m) => m.pinned).lastOrNull;
    final answered = chat.message(_replyTo);
    final writing = ref.watch(chatsProvider).typing.contains(chat.id);
    final group = chat.isGroup;
    final calls = !group && ref.watch(callsRepositoryProvider) != null;
    final presence = group ? null : ref.watch(presenceProvider)[chat.username];
    final offline =
        ref.watch(chatsProvider).failure == AuthFailureReason.offline;
    final handle = group
        ? chat.members.values.map((m) => m.displayName).join(', ')
        : presenceText(context, presence, DateTime.now()) ??
              '@${chat.username}';
    String shownText(ChatMessage m) =>
        m.deleted ? l10n.messageDeleted : voiceLine(l10n, m) ?? m.text;
    final rows = albums(shown);
    final pending = [
      for (final job in ref.watch(outboxProvider))
        if (job.kind == JobKind.chat &&
            job.target == chat.id &&
            chat.message(job.id) == null &&
            (search == null || search.isEmpty))
          job,
    ];
    final prefs = ref.watch(preferencesProvider);
    _watchEar(prefs.raiseToTalk);
    // A conversation's own theme wins over the general one.
    final bubbleColor = chatThemes.elementAtOrNull(
      chat.theme == 0 ? prefs.chatTheme : chat.theme,
    );
    final chosen = [
      for (final m in chat.messages)
        if (_selected.contains(m.id)) m,
    ];
    final selecting = chosen.isNotEmpty;
    final held = chosen.length == 1 && !chosen.single.deleted ? _heldAt : null;
    final page = Scaffold(
      appBar: selecting
          ? _selectionBar(chosen)
          : search != null
          ? AppBar(
              leading: IconButton(
                tooltip: l10n.close,
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _search = null),
              ),
              title: TextField(
                inputFormatters: [LengthLimitingTextInputFormatter(100)],
                autofocus: true,
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: l10n.search,
                  border: InputBorder.none,
                ),
              ),
            )
          : AppBar(
              toolbarHeight: 66,
              titleSpacing: 0,
              backgroundColor: scheme.surface,
              surfaceTintColor: Colors.transparent,
              title: InkWell(
                onTap: () => context.push(
                  group
                      ? Routes.groupInfo(chat.id)
                      : Routes.contactInfo(chat.id),
                ),
                child: Row(
                  children: [
                    Avatar(
                      chat.displayName,
                      radius: 22,
                      photo: false,
                      group: group,
                      online: presence?.online ?? false,
                      image: group
                          ? chat.photoBytes
                          : ref.watch(avatarProvider(chat.username)).value,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PremiumName(
                            chat.displayName,
                            username: chat.isGroup ? '' : chat.username,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Row(
                            spacing: 6,
                            children: [
                              if (offline) const NetworkSpinner(size: 10),
                              Flexible(
                                child: MovingText(
                                  writing
                                      ? l10n.typingNow
                                      : chat.timer > 0
                                      ? '$handle · ⏱ '
                                            '${timerLabel(l10n, chat.timer)}'
                                      : handle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: writing
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                // With calls, search and the security code move to the menu.
                if (calls)
                  for (final video in [true, false])
                    IconButton(
                      tooltip: video ? l10n.videoCall : l10n.audioCall,
                      color: scheme.primary,
                      icon: Icon(
                        video ? Icons.videocam_outlined : Icons.call_outlined,
                      ),
                      onPressed: () =>
                          startCall(context, chat.id, video: video),
                    )
                else
                  IconButton(
                    tooltip: l10n.search,
                    icon: const Icon(Icons.search),
                    onPressed: () => setState(() => _search = ''),
                  ),
                PopupMenuButton<String>(
                  tooltip: l10n.more,
                  constraints: menuWidth,
                  onSelected: (value) => _option(value, chat),
                  itemBuilder: (context) => [
                    if (calls) menuItem('search', l10n.search),
                    menuItem('timer', l10n.disappearing),
                    menuItem('theme', l10n.chatTheme),
                    menuItem(
                      'archive',
                      chat.archived ? l10n.unarchive : l10n.archive,
                    ),
                    menuItem('export', l10n.exportChat),
                    menuItem('clear', l10n.clearChat),
                  ],
                ),
              ],
            ),
      body: Wallpaper(
        chat: chat.id,
        child: SafeArea(
          child: Column(
            children: [
              if ((ref.read(chatsProvider).messaging?.away.contains(chat.id) ??
                      false) &&
                  chat.messages.any((m) => m.waiting))
                Material(
                  color: scheme.surfaceContainerHigh,
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.schedule, size: 20),
                    title: Text(
                      group ? l10n.awayGroup : l10n.awayPeer(chat.displayName),
                    ),
                  ),
                ),
              if (pinned != null)
                Material(
                  color: scheme.surfaceContainerHigh,
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.push_pin, size: 20),
                    title: Text(
                      pinned.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      tooltip: l10n.unpin,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => _pin(pinned.id, false),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(14),
                  // The notice sits above the oldest message.
                  itemCount: rows.length + pending.length + 1,
                  itemBuilder: (context, at) {
                    if (at < pending.length) {
                      return _pendingBubble(pending[pending.length - 1 - at]);
                    }
                    final index = at - pending.length;
                    if (index == rows.length) {
                      return EncryptionNotice(chat.displayName, group: group);
                    }
                    // One message, or those sent together as one.
                    final row = rows[rows.length - 1 - index];
                    final message = row.first;
                    final last = row.last;
                    final together = row.length > 1;
                    final marked = row.any((m) => _selected.contains(m.id));
                    return SwipeToReply(
                      key: ValueKey(message.id),
                      onReply: message.deleted || selecting
                          ? null
                          : () => _answer(message.id),
                      child: GestureDetector(
                        behavior: selecting ? HitTestBehavior.opaque : null,
                        onTap: selecting ? () => _toggle(row) : null,
                        onLongPressStart: (press) => selecting
                            ? _toggle(row)
                            : _select(row, press.globalPosition.dy),
                        onSecondaryTapUp: (press) => selecting
                            ? _toggle(row)
                            : _select(row, press.globalPosition.dy),
                        child: ColoredBox(
                          color: marked
                              ? scheme.primary.withValues(alpha: 0.18)
                              : Colors.transparent,
                          child: AbsorbPointer(
                            absorbing: selecting,
                            child: Bubble(
                              plain:
                                  message.card != null ||
                                  message.capsule != null,
                              DemoMessage(
                                shownText(message),
                                dates.formatTimeOfDay(
                                  TimeOfDay.fromDateTime(last.sentAt),
                                ),
                                mine: message.mine,
                              ),
                              author: group && !message.mine
                                  ? chat.authorOf(message)
                                  : null,
                              authorColor: chat.colourOf(message),
                              // Ticks say what is true of every one of them.
                              waiting: row.any((m) => m.waiting),
                              failed: row.any((m) => m.failed),
                              received: row.every(
                                (m) => m.status >= ChatMessage.delivered,
                              ),
                              // In a group, how many have read it.
                              views: group && message.mine && !message.deleted
                                  ? row
                                        .map((m) => m.readBy.length)
                                        .reduce((a, b) => a < b ? a : b)
                                  : null,
                              seen: row.every(
                                (m) => m.status >= ChatMessage.read,
                              ),
                              edited: message.edited && !message.deleted
                                  ? l10n.edited
                                  : null,
                              faded: message.deleted,
                              preview: message.preview,
                              style: prefs.bubbleStyle,
                              corners: prefs.bubbleCorners.toDouble(),
                              reactions: row
                                  .map((m) => m.reactions)
                                  .firstWhere(
                                    (r) => r.isNotEmpty,
                                    orElse: () => message.reactions,
                                  ),
                              starred: message.starred,
                              forwarded: message.forwarded && !message.deleted,
                              color: bubbleColor,
                              textScale: prefs.messageScale,
                              textColor: messageColors.elementAtOrNull(
                                prefs.messageColor,
                              ),
                              quote: message.statusQuote != null
                                  ? '${l10n.statusReplyLabel} · ${message.statusQuote}'
                                  : message.replyTo == null
                                  ? null
                                  : switch (chat.message(message.replyTo)) {
                                      final quoted? => shownText(quoted),
                                      null => l10n.messageUnavailable,
                                    },
                              child: together
                                  ? AlbumContent(
                                      [
                                        for (final one in row)
                                          (
                                            media: one.media!,
                                            load: () => ref
                                                .read(chatsProvider)
                                                .messaging!
                                                .mediaBytes(one.media!),
                                            held: one.mine
                                                ? null
                                                : () => ref
                                                      .read(chatsProvider)
                                                      .messaging!
                                                      .hasFile(one.media!),
                                            source: one.media!.video
                                                ? () => ref
                                                      .read(chatsProvider)
                                                      .messaging!
                                                      .mediaSource(one.media!)
                                                : null,
                                            onLongPress: () => _select(row),
                                          ),
                                      ],
                                      caption: row
                                          .where(
                                            (m) => m.text != m.media!.label,
                                          )
                                          .map((m) => m.text)
                                          .join('\n'),
                                      captionColor: message.mine
                                          ? scheme.onPrimary
                                          : scheme.onSurface,
                                      around: () => _gallery(chat, prefs),
                                    )
                                  : message.call != null
                                  ? _CallTrace(message)
                                  : message.capsule != null
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        CapsuleView(
                                          message.capsule!,
                                          mine: message.mine,
                                          enabled:
                                              !message.waiting &&
                                              !message.failed,
                                          onOpen: () => _deliver(
                                            () => ref
                                                .read(chatsProvider.notifier)
                                                .openCapsule(
                                                  chat.id,
                                                  message.id,
                                                ),
                                          ),
                                          onCancel: () => _deliver(
                                            () => ref
                                                .read(chatsProvider.notifier)
                                                .cancelCapsule(
                                                  chat.id,
                                                  message.id,
                                                ),
                                          ),
                                        ),
                                        if (message.media != null)
                                          MediaContent(
                                            message.media!,
                                            held: () => ref
                                                .read(chatsProvider)
                                                .messaging!
                                                .hasFile(message.media!),
                                            () => ref
                                                .read(chatsProvider)
                                                .messaging!
                                                .mediaBytes(message.media!),
                                            source: message.media!.video
                                                ? () => ref
                                                      .read(chatsProvider)
                                                      .messaging!
                                                      .mediaSource(
                                                        message.media!,
                                                      )
                                                : null,
                                            around: () => _gallery(chat, prefs),
                                          ),
                                      ],
                                    )
                                  : message.card != null
                                  ? LivingCardView(
                                      message.card!,
                                      // Nobody else has it before it has left.
                                      enabled:
                                          !message.waiting && !message.failed,
                                      canClose:
                                          message.mine ||
                                          (chat
                                                  .members[ref
                                                      .read(chatsProvider)
                                                      .messaging
                                                      ?.userId]
                                                  ?.admin ??
                                              false),
                                      nameOf: (id) =>
                                          chat.members[id]?.displayName ??
                                          chat.displayName,
                                      onVote: (choices) => _deliver(
                                        () => ref
                                            .read(chatsProvider.notifier)
                                            .vote(chat.id, message.id, choices),
                                      ),
                                      onTick: (item, done) => _deliver(
                                        () => ref
                                            .read(chatsProvider.notifier)
                                            .tick(
                                              chat.id,
                                              message.id,
                                              item,
                                              done,
                                            ),
                                      ),
                                      onClose: () => _deliver(
                                        () => ref
                                            .read(chatsProvider.notifier)
                                            .closeCard(chat.id, message.id),
                                      ),
                                    )
                                  : message.place != null
                                  ? PlaceCard(
                                      message.place!,
                                      mine: message.mine,
                                    )
                                  : message.media != null
                                  ? MediaContent(
                                      message.media!,
                                      held: message.mine
                                          ? null
                                          : () => ref
                                                .read(chatsProvider)
                                                .messaging!
                                                .hasFile(message.media!),
                                      () => ref
                                          .read(chatsProvider)
                                          .messaging!
                                          .mediaBytes(message.media!),
                                      caption:
                                          message.text == message.media!.label
                                          ? ''
                                          : message.text,
                                      source: message.media!.video
                                          ? () => ref
                                                .read(chatsProvider)
                                                .messaging!
                                                .mediaSource(message.media!)
                                          : null,
                                      captionColor: message.mine
                                          ? scheme.onPrimary
                                          : scheme.onSurface,
                                      around: () => _gallery(chat, prefs),
                                    )
                                  : message.voiceSeconds == null
                                  ? null
                                  : VoicePlayer(
                                      load: () async => ref
                                          .read(chatsProvider)
                                          .messaging
                                          ?.voice(message),
                                      label: message.text.replaceFirst(
                                        '🎤 ',
                                        '',
                                      ),
                                      color: message.mine
                                          ? scheme.onPrimary
                                          : scheme.onSurface,
                                      playLabel: l10n.play,
                                      pauseLabel: l10n.pause,
                                      goneLabel: l10n.mediaGone,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              ScheduledBar(ScheduledKind.chat, widget.chatId),
              if (_editing != null)
                _Above(
                  icon: Icons.edit_outlined,
                  text: l10n.editing,
                  onClose: _stopEditing,
                ),
              if (answered != null)
                _Above(
                  icon: Icons.reply,
                  who: answered.mine
                      ? null
                      : group
                      ? chat.members[answered.from]?.displayName
                      : chat.displayName,
                  text: shownText(answered),
                  onClose: () => setState(() => _replyTo = null),
                ),
              if (chat.left ||
                  !chat.maySend(ref.watch(chatsProvider).messaging?.userId))
                Padding(
                  padding: const EdgeInsets.all(Spacing.s),
                  child: ComposerGround(
                    child: Center(
                      child: Text(
                        chat.left ? l10n.notAMember : l10n.adminsOnly,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                )
              else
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
                          // The keyboard takes the place of the emojis.
                          onTapField: () {
                            if (_emoji) setState(() => _emoji = false);
                          },
                          onChanged: (value) {
                            if (value.trim().isNotEmpty) {
                              ref.read(chatsProvider.notifier).writing(chat.id);
                            }
                          },
                          onAttach: _attach,
                          onSend: _send,
                          onSendLater: _sendLater,
                          onRecord: _record,
                        ),
                ),
              if (_emoji)
                SizedBox(
                  // Smaller while the keyboard is up for the search.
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
    if (held == null) return page;
    // Above the message, and never under the title.
    final top = (held - 100).clamp(
      MediaQuery.paddingOf(context).top + 70,
      MediaQuery.sizeOf(context).height - 160,
    );
    return Stack(
      children: [
        page,
        Positioned(
          left: 8,
          right: 8,
          top: top,
          child: Center(
            child: ReactionBar(
              mine: chosen.single.myReaction,
              onReact: (emoji) => _react(chosen.single, emoji),
              onMore: () => _moreReactions(chosen.single),
            ),
          ),
        ),
      ],
    );
  }
}

/// The messages, those sent together gathered: photos and videos of one album
/// that follow each other, from one person. A file, or a deleted one, stands
/// alone.
List<List<ChatMessage>> albums(List<ChatMessage> messages) {
  String? of(ChatMessage m) =>
      m.deleted || m.media == null || m.media!.file ? null : m.media!.album;
  final rows = <List<ChatMessage>>[];
  for (final message in messages) {
    final album = of(message);
    final before = rows.lastOrNull?.last;
    if (album != null &&
        before != null &&
        of(before) == album &&
        before.from == message.from &&
        before.mine == message.mine) {
      rows.last.add(message);
    } else {
      rows.add([message]);
    }
  }
  return rows;
}

/// its own, to be read whatever the wallpaper.
class _Above extends StatelessWidget {
  const _Above({
    required this.icon,
    required this.text,
    required this.onClose,
    this.who,
  });

  final IconData icon;
  final String? who;
  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Material(
        color: scheme.surfaceContainerLowest,
        elevation: 1,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: scheme.primary, width: 4)),
          ),
          child: ListTile(
            dense: true,
            leading: Icon(icon, color: scheme.primary),
            title: who == null
                ? null
                : Text(
                    who!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
            subtitle: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurface, fontSize: 14),
            ),
            trailing: IconButton(
              tooltip: AppLocalizations.of(context).cancel,
              icon: Icon(Icons.close, size: 20, color: scheme.onSurface),
              onPressed: onClose,
            ),
          ),
        ),
      ),
    );
  }
}

/// What a conversation keeps of a call.
class _CallTrace extends StatelessWidget {
  const _CallTrace(this.message);

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final color = message.mine ? scheme.onPrimary : scheme.onSurface;
    final video = message.call == 'video';
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        Icon(video ? Icons.videocam : Icons.call, color: color),
        Flexible(
          child: Text(
            video ? l10n.videoCall : l10n.audioCall,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
