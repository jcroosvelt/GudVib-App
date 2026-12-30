import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gudvib_widget/gudvib_widget.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/device/share_bridge.dart';
import '../../l10n/app_localizations.dart';
import '../home_widget/home_widget.dart';
import '../settings/language.dart';
import '../stories/presentation/status_actions.dart';
import '../account/avatars.dart';
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../lock/app_lock.dart';
import '../settings/preferences.dart';
import 'share_screen.dart';

/// Opens what another application shares, and keeps the recent conversations
/// of the share menu.
class ShareSync extends ConsumerStatefulWidget {
  const ShareSync({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<ShareSync> createState() => _ShareSyncState();
}

class _ShareSyncState extends ConsumerState<ShareSync> {
  late final _resumed = AppLifecycleListener(onResume: _take);

  /// What the widget last showed.
  String? _shown;

  /// What the share menu was last told.
  String? _told;
  var _taking = false;

  @override
  void initState() {
    super.initState();
    _resumed;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _changed();
      unawaited(_take());
    });
  }

  @override
  void dispose() {
    _resumed.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    unawaited(_publish());
  }

  /// Signed in with the conversations read: only then can they be offered.
  Future<void> _take() async {
    final bridge = ref.read(shareBridgeProvider);
    if (bridge == null || _taking) return;
    if (ref.read(chatsProvider).messaging == null) return;
    _taking = true;
    try {
      final shared = await bridge.take();
      if (shared == null || !mounted) return;
      final navigator = widget.router.routerDelegate.navigatorKey.currentState;
      if (navigator == null) return;
      if (shared.open case final open?) {
        switch (open) {
          case 'message':
            unawaited(widget.router.push<void>(Routes.contacts));
          case 'call':
            unawaited(widget.router.push<void>(Routes.newCall));
          case 'status':
            widget.router.go(Routes.stories);
            unawaited(addStatus(navigator.context, ref));
        }
        return;
      }
      if (shared.empty) {
        // A shortcut of the launcher, without anything to send.
        final chat = ref
            .read(chatsProvider)
            .conversations
            .where((c) => c.id == shared.chat)
            .firstOrNull;
        if (chat != null) widget.router.push('/chat/${chat.id}');
        return;
      }
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => ShareScreen(shared)),
        ),
      );
    } finally {
      _taking = false;
    }
  }

  /// The four latest conversations; none behind a lock or a disguised icon.
  List<Conversation> _recent() {
    final prefs = ref.read(preferencesProvider);
    final state = ref.read(chatsProvider);
    final messaging = state.messaging;
    if (!prefs.directShare ||
        messaging == null ||
        ref.read(lockProvider).hasPin ||
        disguisedIcons.contains(prefs.appIcon)) {
      return const [];
    }
    DateTime last(Conversation c) =>
        c.messages.isEmpty ? DateTime(0) : c.messages.last.sentAt;
    final found = [
      for (final chat in state.conversations)
        if (!chat.locked &&
            !chat.archived &&
            !chat.left &&
            chat.messages.isNotEmpty &&
            chat.maySend(messaging.userId))
          chat,
    ]..sort((a, b) => last(b).compareTo(last(a)));
    return found.take(4).toList();
  }

  Future<void> _publish() async {
    final bridge = ref.read(shareBridgeProvider);
    if (bridge == null) return;
    // Names are not given out before knowing whether there is a code.
    await ref.read(lockProvider.notifier).restored;
    if (!mounted) return;
    // Not yet read is not signed out: the menu keeps what it has.
    if (_told == null && ref.read(chatsProvider).messaging == null) return;
    await _widget();
    if (!mounted) return;
    final chats = _recent();
    final targets = <ShareTarget>[
      for (final chat in chats)
        (
          id: chat.id,
          name: chat.displayName,
          photo: chat.isGroup
              ? chat.photoBytes
              : ref.read(avatarProvider(chat.username)).value,
        ),
    ];
    final told = [
      for (final t in targets) '${t.id} ${t.name} ${t.photo?.length}',
    ].join('\n');
    if (told == _told) return;
    _told = told;
    await bridge.recent(targets);
  }

  /// The widget of the home screen follows the conversations.
  Future<void> _widget() async {
    final state = ref.read(chatsProvider);
    final content = homeWidgetContent(
      l10n: AppLocalizations.of(context),
      signedIn: state.messaging != null,
      hasCode: ref.read(lockProvider).hasPin,
      appIcon: ref.read(preferencesProvider).appIcon,
      conversations: state.conversations,
    );
    final told = jsonEncode(content);
    if (told == _shown) return;
    _shown = told;
    await showOnHomeScreen(content);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(languageProvider, (_, _) => _changed());
    ref.listen(chatsProvider.select((s) => s.messaging), (_, _) => _take());
    ref.listen(chatsProvider, (_, _) => _changed());
    ref.listen(preferencesProvider, (_, _) => _changed());
    ref.listen(lockProvider, (_, _) => _changed());
    return widget.child;
  }
}
