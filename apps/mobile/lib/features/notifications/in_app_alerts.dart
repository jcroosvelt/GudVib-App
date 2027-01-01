import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/data/account_slots.dart';
import '../calls/data/call_tone.dart';
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../lives/presentation/live_screen.dart';
import '../settings/preferences.dart';
import 'data/phone_notices.dart';
import 'data/push.dart';
import 'notices.dart';

/// Conversations of [after] with a message that was not there in [before] and
/// that the settings let us announce.
List<Conversation> toAnnounce(
  Map<String, int> before,
  List<Conversation> after,
  Preferences prefs,
  String openPath,
) => [
  for (final chat in after)
    if (chat.unread > (before[chat.id] ?? 0) &&
        !prefs.mutedChats.contains(chat.id) &&
        (chat.isGroup ? prefs.notifyGroups : prefs.notifyChats) &&
        openPath != Routes.chat(chat.id))
      chat,
];

/// A banner and a vibration for a message received while the app is open.
class InAppAlerts extends ConsumerStatefulWidget {
  const InAppAlerts({
    required this.messenger,
    required this.router,
    required this.child,
    super.key,
  });

  final GlobalKey<ScaffoldMessengerState> messenger;
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<InAppAlerts> createState() => _InAppAlertsState();
}

class _InAppAlertsState extends ConsumerState<InAppAlerts> {
  /// Unread messages at the last look; null until the first one is loaded.
  Map<String, int>? _unread;

  Timer? _reminder;
  var _reminded = 0;

  /// Broadcasts already known; null until the first look.
  Set<String>? _lives;

  /// Who shared my statuses again, as last seen; null until the first look.
  Set<String>? _shares;

  @override
  void dispose() {
    _reminder?.cancel();
    super.dispose();
  }

  void _signal(Preferences prefs, bool group) {
    // Out of sight, the phone's own notification already rings.
    final seen = WidgetsBinding.instance.lifecycleState;
    if (ref.read(pushActiveProvider) &&
        seen != null &&
        seen != AppLifecycleState.resumed) {
      return;
    }
    if (prefs.inAppSounds) {
      unawaited(playMessageTone(group ? prefs.toneGroups : prefs.toneChats));
    }
    if (prefs.inAppVibrate &&
        (group ? prefs.vibrateGroups : prefs.notifyVibrate)) {
      unawaited(HapticFeedback.vibrate());
    }
  }

  /// The last message seen in the conversation on screen.
  (String chat, String? message)? _open;

  /// The sound of a message arriving in the conversation on screen.
  void _soundInChat(ChatsState state, Preferences prefs) {
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    final chat = state.conversations
        .where((c) => Routes.chat(c.id) == path)
        .firstOrNull;
    if (chat == null) {
      _open = null;
      return;
    }
    final last = chat.messages.lastOrNull;
    final before = _open;
    _open = (chat.id, last?.id);
    if (before == null || before.$1 != chat.id || last == null) return;
    if (before.$2 == last.id || last.mine || !prefs.chatSounds) return;
    if (prefs.mutedChats.contains(chat.id)) return;
    unawaited(
      playMessageTone(chat.isGroup ? prefs.toneGroups : prefs.toneChats),
    );
  }

  /// Three more times, at the chosen interval, while something stays unread.
  void _remind(int minutes) {
    _reminder?.cancel();
    _reminded = 0;
    _reminder = Timer.periodic(Duration(minutes: minutes), (timer) {
      final prefs = ref.read(preferencesProvider);
      final waiting = ref
          .read(chatsProvider)
          .conversations
          .where(
            (c) =>
                c.unread > 0 &&
                !prefs.mutedChats.contains(c.id) &&
                (c.isGroup ? prefs.notifyGroups : prefs.notifyChats),
          )
          .firstOrNull;
      if (prefs.repeatMinutes == 0 || waiting == null || ++_reminded > 3) {
        timer.cancel();
        return;
      }
      _signal(prefs, waiting.isGroup);
    });
  }

  /// A banner for a broadcast that has just started.
  void _announceLives(ChatsState state) {
    final before = _lives;
    _lives = {for (final live in state.lives) live.id};
    if (before == null) return;
    final prefs = ref.read(preferencesProvider);
    for (final live in state.lives) {
      final chat = state.byId(live.chatId);
      if (before.contains(live.id) ||
          DateTime.now().difference(live.at) > const Duration(minutes: 2) ||
          chat == null ||
          // A locked conversation gives nothing away.
          chat.locked ||
          !prefs.notifyChats ||
          prefs.mutedChats.contains(chat.id) ||
          prefs.statusMuted.contains(live.author)) {
        continue;
      }
      final l10n = AppLocalizations.of(widget.messenger.currentContext!);
      _signal(prefs, false);
      if (!prefs.inAppBanner) return;
      widget.messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.liveStarted(chat.displayName)),
            action: SnackBarAction(
              label: l10n.liveWatch,
              onPressed: () {
                final context =
                    widget.router.routerDelegate.navigatorKey.currentContext;
                if (context != null) watchLive(context, live);
              },
            ),
            persist: false,
          ),
        );
      return;
    }
  }

  /// A banner when someone shares a status of mine again.
  void _announceShares(ChatsState state) {
    final now = {
      for (final post in state.statuses)
        if (post.mine)
          for (final who in post.sharedBy) '${post.id} $who',
    };
    final before = _shares;
    _shares = now;
    if (before == null) return;
    final news = now.difference(before).firstOrNull;
    final prefs = ref.read(preferencesProvider);
    if (news == null || !prefs.notifyChats) return;
    final who = news.substring(news.indexOf(' ') + 1);
    final about = news.substring(0, news.indexOf(' '));
    final group = state.byId(
      state.statuses.where((p) => p.mine && p.id == about).firstOrNull?.group ??
          '',
    );
    final name = [
      // In a group, an anonymous owner stays "Admin".
      if (group?.hides(who) ?? false) group!.members[who]!.displayName,
      for (final chat in state.conversations)
        if (!chat.isGroup && chat.peerId == who)
          chat.displayName
        else
          ?chat.members[who]?.displayName,
    ].firstOrNull;
    if (name == null) return;
    final l10n = AppLocalizations.of(widget.messenger.currentContext!);
    _signal(prefs, false);
    if (!prefs.inAppBanner) return;
    widget.messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.statusShared(name)), persist: false),
      );
  }

  Future<void> _tell(Conversation chat, Preferences prefs) async {
    final locale =
        Localizations.maybeLocaleOf(widget.messenger.currentContext!) ??
        const Locale('fr');
    final l10n = AppLocalizations.of(widget.messenger.currentContext!);
    final tone = chat.isGroup ? prefs.toneGroups : prefs.toneChats;
    final notice = chatNotice(
      chat,
      {
        'kind': 'message',
        'body': l10n.newMessageAlert,
        'channel': 'messages_$tone',
      },
      prefs,
      ref.read(chatsProvider).messaging == null ? 0 : await _slot(),
    );
    if (notice == null) return;
    try {
      await showNotice(notice, locale);
    } catch (_) {
      // No notifications here, as in a test.
    }
  }

  Future<int> _slot() async {
    try {
      return await activeSlot(ref.read(accountStoreProvider));
    } catch (_) {
      return 0;
    }
  }

  void _look(ChatsState state) {
    if (state.loading) {
      _unread = null;
      _lives = null;
      _shares = null;
      _open = null;
      return;
    }
    _announceLives(state);
    _announceShares(state);
    final before = _unread;
    _unread = {for (final c in state.conversations) c.id: c.unread};
    if (before == null) return;
    final prefs = ref.read(preferencesProvider);
    _soundInChat(state, prefs);
    final news = toAnnounce(
      before,
      state.conversations,
      prefs,
      widget.router.routerDelegate.currentConfiguration.uri.path,
    );
    if (news.isEmpty) return;
    final chat = news.first;
    final l10n = AppLocalizations.of(widget.messenger.currentContext!);
    // A locked conversation gives nothing away.
    final preview = prefs.notifyPreview && !chat.locked;
    final last = chat.messages.lastOrNull;
    final text = !preview || last == null
        ? l10n.newMessageAlert
        : chat.isGroup
        ? '${chat.displayName}\n${chat.authorOf(last)} : ${last.text}'
        : '${chat.displayName}\n${last.text}';
    if (prefs.repeatMinutes > 0) _remind(prefs.repeatMinutes);
    // The phone's own notification, as when the application is closed: it has
    // the face, the words and the button to answer.
    final seen = WidgetsBinding.instance.lifecycleState;
    if (prefs.inAppBanner &&
        ref.read(pushActiveProvider) &&
        (seen == null || seen == AppLifecycleState.resumed)) {
      unawaited(_tell(chat, prefs));
      return;
    }
    _signal(prefs, chat.isGroup);
    if (!prefs.inAppBanner) return;
    widget.messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
          action: SnackBarAction(
            label: l10n.openAction,
            onPressed: () => widget.router.push(Routes.chat(chat.id)),
          ),
          persist: false,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(chatsProvider, (_, state) => _look(state));
    return widget.child;
  }
}
