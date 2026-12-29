import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../l10n/app_localizations.dart';
import '../calls/data/call_tone.dart';
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../settings/preferences.dart';
import 'data/push.dart';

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
    unawaited(playMessageTone(group ? prefs.toneGroups : prefs.toneChats));
    if (group ? prefs.vibrateGroups : prefs.notifyVibrate) {
      unawaited(HapticFeedback.vibrate());
    }
  }

  /// Three more times, two minutes apart, while something stays unread.
  void _remind() {
    _reminder?.cancel();
    _reminded = 0;
    _reminder = Timer.periodic(const Duration(minutes: 2), (timer) {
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
      if (!prefs.reminders || waiting == null || ++_reminded > 3) {
        timer.cancel();
        return;
      }
      _signal(prefs, waiting.isGroup);
    });
  }

  void _look(ChatsState state) {
    if (state.loading) {
      _unread = null;
      return;
    }
    final before = _unread;
    _unread = {for (final c in state.conversations) c.id: c.unread};
    if (before == null) return;
    final prefs = ref.read(preferencesProvider);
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
    _signal(prefs, chat.isGroup);
    if (prefs.reminders) _remind();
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
