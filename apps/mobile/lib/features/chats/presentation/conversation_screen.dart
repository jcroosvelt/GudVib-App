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
import '../chats_controller.dart';
import '../data/chat_models.dart';
import '../data/messaging.dart';
import '../data/voice_recorder.dart';
import '../../../core/device/proximity.dart';
import 'chat_options.dart';
import 'chat_theme_sheet.dart';
import 'living_card_view.dart';
import 'capsule_view.dart';
import 'conversation_parts.dart';
import 'encryption_notice.dart';
import '../../calls/data/calls_repository.dart';
import '../../calls/presentation/call_screen.dart';
import '../../media/presentation/media_views.dart';
import '../../media/presentation/pick_media.dart';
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
  Future<void> _leaving = Future.value();
  var _emoji = false;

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
    // The field is free at once: the next message can be written and sent
    // while this one leaves, one after the other.
    final chats = ref.read(chatsProvider.notifier);
    final chatId = widget.chatId;
    final replyTo = _replyTo;
    _input.clear();
    setState(() => _replyTo = null);
    final before = _leaving;
    final turn = Completer<void>();
    _leaving = turn.future;
    await before;
    final left = await _attempt(
      () => chats.send(chatId, text, replyTo: replyTo),
    );
    turn.complete();
    // What did not leave comes back to the field, so that nothing is lost.
    if (!left && mounted) {
      _input.text = [text, if (_input.text.isNotEmpty) _input.text].join('\n');
      setState(() => _replyTo ??= replyTo);
    }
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
    // Kept until it has left, to try again.
    _ready = voice;
    await _deliver(() async {
      await ref
          .read(chatsProvider.notifier)
          .sendVoice(widget.chatId, voice, replyTo: _replyTo);
      if (mounted) {
        setState(() {
          _recording = null;
          _ready = null;
        });
      }
    });
  }

  Future<void> _attach() async {
    // Taken now: several keep leaving even if this conversation is closed.
    final chats = ref.read(chatsProvider.notifier);
    final words = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final chatId = widget.chatId;
    var queue = Future<void>.value();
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
        queue = queue.then(
          (_) => _attempt(
            () => chats.sendMedia(
              chatId,
              media.draft,
              caption: media.caption,
              replyTo: answering,
            ),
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
    await _deliver(
      () => ref
          .read(chatsProvider.notifier)
          .sendMedia(
            widget.chatId,
            picked.draft,
            caption: picked.caption,
            replyTo: _replyTo,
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

  /// Writes an answer to the message [id], keyboard open.
  void _answer(String id) {
    _editing = null;
    setState(() {
      _replyTo = id;
      _emoji = false;
    });
    _writing.requestFocus();
  }

  Future<void> _messageActions(ChatMessage message) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    Widget item(IconData icon, String label, String value) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () => Navigator.pop(context, value),
    );
    var action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!message.deleted) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.s),
                child: Wrap(
                  spacing: 4,
                  children: [
                    for (final emoji in const [
                      '👍',
                      '❤️',
                      '😂',
                      '😮',
                      '😢',
                      '🙏',
                    ])
                      IconButton(
                        isSelected: message.myReaction == emoji,
                        onPressed: () => Navigator.pop(context, 'react:$emoji'),
                        icon: Text(emoji, style: const TextStyle(fontSize: 24)),
                        style: IconButton.styleFrom(
                          backgroundColor: message.myReaction == emoji
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                        ),
                      ),
                    IconButton(
                      tooltip: l10n.emojiMore,
                      onPressed: () => Navigator.pop(context, 'more'),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
              item(Icons.reply, l10n.reply, 'reply'),
              item(Icons.copy, l10n.copy, 'copy'),
              if (message.call == null && message.capsule == null)
                item(Icons.forward, l10n.forward, 'forward'),
              if (message.canEdit)
                item(Icons.edit_outlined, l10n.editMessage, 'edit'),
              if (message.canDeleteForAll)
                item(Icons.delete_forever, l10n.deleteForAll, 'deleteAll'),
            ],
            if (!message.deleted)
              item(
                message.starred ? Icons.star : Icons.star_outline,
                message.starred ? l10n.removeFavorite : l10n.addFavorite,
                'star',
              ),
            if (!message.deleted)
              item(
                Icons.push_pin_outlined,
                message.pinned ? l10n.unpin : l10n.pinMessage,
                'pin',
              ),
            item(Icons.delete_outline, l10n.deleteForMe, 'delete'),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    void onMessage(void Function(ChatMessage m) change) => _edit((chat) {
      final found = chat.message(message.id);
      if (found != null) change(found);
    });
    if (action == 'more') {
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
      action = 'react:$emoji';
    }
    if (action.startsWith('react:')) {
      // The same emoji again takes it back.
      final emoji = action.substring(6);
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
    switch (action) {
      case 'reply':
        _answer(message.id);
      case 'edit':
        _input.text = message.text;
        setState(() {
          _editing = message.id;
          _replyTo = null;
        });
      case 'deleteAll':
        await _deliver(
          () => ref
              .read(chatsProvider.notifier)
              .deleteForAll(widget.chatId, message.id),
        );
      case 'forward':
        await _forward(message);
      case 'copy':
        await Clipboard.setData(
          ClipboardData(text: message.place?.map.toString() ?? message.text),
        );
        messenger.showSnackBar(SnackBar(content: Text(l10n.copied)));
      case 'star':
        onMessage((m) => m.starred = !message.starred);
      case 'pin':
        await _pin(message.id, !message.pinned);
      case 'delete':
        await _edit(
          (chat) => chat.messages.removeWhere((m) => m.id == message.id),
        );
    }
  }

  Future<void> _forward(ChatMessage message) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final state = ref.read(chatsProvider);
    final mine = state.messaging?.userId ?? '';
    final to = await _choose<String>(l10n.forwardTo, [
      for (final chat in state.conversations)
        if (chat.id != widget.chatId && chat.maySend(mine))
          (
            chat.id,
            chat.displayName,
            Icon(chat.isGroup ? Icons.group_outlined : Icons.person_outline),
          ),
    ]);
    if (to == null || !mounted) return;
    await _deliver(() async {
      final sent = await ref
          .read(chatsProvider.notifier)
          .forward(widget.chatId, message, to);
      messenger.showSnackBar(
        SnackBar(content: Text(sent ? l10n.forwarded : l10n.mediaGone)),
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
    child: _page(context),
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
    final prefs = ref.watch(preferencesProvider);
    _watchEar(prefs.raiseToTalk);
    // A conversation's own theme wins over the general one.
    final bubbleColor = chatThemes.elementAtOrNull(
      chat.theme == 0 ? prefs.chatTheme : chat.theme,
    );
    return Scaffold(
      appBar: search != null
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
                  itemCount: rows.length + 1,
                  itemBuilder: (context, index) {
                    if (index == rows.length) {
                      return EncryptionNotice(chat.displayName, group: group);
                    }
                    // One message, or those sent together as one.
                    final row = rows[rows.length - 1 - index];
                    final message = row.first;
                    final last = row.last;
                    final together = row.length > 1;
                    return SwipeToReply(
                      key: ValueKey(message.id),
                      onReply: message.deleted
                          ? null
                          : () => _answer(message.id),
                      child: GestureDetector(
                        onLongPress: () => _messageActions(message),
                        onSecondaryTap: () => _messageActions(message),
                        child: Bubble(
                          plain:
                              message.card != null || message.capsule != null,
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
                          seen: row.every((m) => m.status >= ChatMessage.read),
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
                                        onLongPress: () => _messageActions(one),
                                      ),
                                  ],
                                  caption: row
                                      .where((m) => m.text != m.media!.label)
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CapsuleView(
                                      message.capsule!,
                                      mine: message.mine,
                                      enabled:
                                          !message.waiting && !message.failed,
                                      onOpen: () => _deliver(
                                        () => ref
                                            .read(chatsProvider.notifier)
                                            .openCapsule(chat.id, message.id),
                                      ),
                                      onCancel: () => _deliver(
                                        () => ref
                                            .read(chatsProvider.notifier)
                                            .cancelCapsule(chat.id, message.id),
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
                                                  .mediaSource(message.media!)
                                            : null,
                                        around: () => _gallery(chat, prefs),
                                      ),
                                  ],
                                )
                              : message.card != null
                              ? LivingCardView(
                                  message.card!,
                                  // Nobody else has it before it has left.
                                  enabled: !message.waiting && !message.failed,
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
                                        .tick(chat.id, message.id, item, done),
                                  ),
                                  onClose: () => _deliver(
                                    () => ref
                                        .read(chatsProvider.notifier)
                                        .closeCard(chat.id, message.id),
                                  ),
                                )
                              : message.place != null
                              ? PlaceCard(message.place!, mine: message.mine)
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
                                  caption: message.text == message.media!.label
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
                                  label: message.text.replaceFirst('🎤 ', ''),
                                  color: message.mine
                                      ? scheme.onPrimary
                                      : scheme.onSurface,
                                  playLabel: l10n.play,
                                  pauseLabel: l10n.pause,
                                  goneLabel: l10n.mediaGone,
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
                  child: _Recording(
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
                      ? Row(
                          children: [
                            IconButton(
                              style: IconButton.styleFrom(
                                backgroundColor: scheme.surfaceContainerLowest,
                              ),
                              tooltip: l10n.cancel,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: _cancelRecording,
                            ),
                            Expanded(
                              child: _Recording(
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.fiber_manual_record,
                                      color: scheme.error,
                                    ),
                                    const SizedBox(width: Spacing.s),
                                    Expanded(
                                      child: Text(
                                        '${l10n.recording} '
                                        '${_recording! ~/ 60}:'
                                        '${(_recording! % 60).toString().padLeft(2, '0')}',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                fixedSize: const Size(52, 52),
                              ),
                              tooltip: l10n.send,
                              icon: const Icon(Icons.send),
                              onPressed: _sending ? null : _sendRecording,
                              onLongPress: _sendRecordingLater,
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: Material(
                                color: scheme.surfaceContainerLowest,
                                elevation: 1,
                                borderRadius: BorderRadius.circular(28),
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    right: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        tooltip: l10n.emoji,
                                        icon: const Icon(
                                          Icons.emoji_emotions_outlined,
                                        ),
                                        onPressed: () {
                                          FocusScope.of(context).unfocus();
                                          setState(() => _emoji = !_emoji);
                                        },
                                      ),
                                      Expanded(
                                        child: TextField(
                                          textCapitalization:
                                              TextCapitalization.sentences,
                                          controller: _input,
                                          focusNode: _writing,
                                          // The keyboard takes the place of
                                          // the emojis.
                                          onTap: () {
                                            if (_emoji) {
                                              setState(() => _emoji = false);
                                            }
                                          },
                                          onChanged: (value) {
                                            if (value.trim().isNotEmpty) {
                                              ref
                                                  .read(chatsProvider.notifier)
                                                  .writing(chat.id);
                                            }
                                          },
                                          textInputAction: prefs.enterSends
                                              ? TextInputAction.send
                                              : TextInputAction.newline,
                                          keyboardType: prefs.enterSends
                                              ? TextInputType.text
                                              : TextInputType.multiline,
                                          onSubmitted: prefs.enterSends
                                              ? (_) => _send()
                                              : null,
                                          minLines: 1,
                                          maxLines: 4,
                                          maxLength: 4000,
                                          decoration: InputDecoration(
                                            hintText: l10n.writeMessage,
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
                                        onPressed: _sending ? null : _attach,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: Spacing.s),
                            // The microphone until something is written.
                            ValueListenableBuilder(
                              valueListenable: _input,
                              builder: (context, value, _) {
                                final empty = value.text.trim().isEmpty;
                                return IconButton.filled(
                                  style: IconButton.styleFrom(
                                    fixedSize: const Size(52, 52),
                                  ),
                                  tooltip: empty
                                      ? l10n.voiceMessage
                                      : l10n.send,
                                  icon: Icon(empty ? Icons.mic : Icons.send),
                                  // Writing is never held up by what is
                                  // still leaving.
                                  onPressed: !empty
                                      ? _send
                                      : _sending
                                      ? null
                                      : _record,
                                  onLongPress: empty ? null : _sendLater,
                                );
                              },
                            ),
                          ],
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
  }
}

/// The ground of the recording line, to be read whatever the wallpaper.
class _Recording extends StatelessWidget {
  const _Recording({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: Spacing.s),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      elevation: 1,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
        child: SizedBox(height: 52, child: child),
      ),
    ),
  );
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

/// What is being answered or corrected, just above the field: on a ground of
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
