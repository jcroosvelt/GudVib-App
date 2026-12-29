// Who is online among the people talked with, and when the others last were.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../demo/demo_mode.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/data/remote_auth_repository.dart';
import '../chats/chats_controller.dart';

/// How often the application says that it is on screen. The server forgets an
/// application silent for a minute.
const presenceEvery = Duration(seconds: 25);

typedef Presence = ({bool online, DateTime? lastSeen});

abstract interface class PresenceSource {
  /// Says whether the application is on screen; gives back what the people of
  /// [watch] let this account see, by username.
  Future<Map<String, Presence>> beat({
    required bool active,
    required List<String> watch,
  });
}

class _RemotePresence implements PresenceSource {
  _RemotePresence(this._session);

  final RemoteAuthRepository _session;

  @override
  Future<Map<String, Presence>> beat({
    required bool active,
    required List<String> watch,
  }) async {
    final body = await _session.authorised(
      (token) => _session.client.postJson(
        'me/presence',
        token: token,
        body: {'active': active, 'watch': watch},
      ),
    );
    return {
      for (final item in body['items'] as List? ?? const [])
        if (item case {'username': final String name, 'online': final bool on})
          name: (
            online: on,
            lastSeen: DateTime.tryParse('${item['lastSeenAt']}')?.toLocal(),
          ),
    };
  }
}

/// Null without a server.
final presenceSourceProvider = Provider<PresenceSource?>((ref) {
  if (ref.watch(demoModeProvider)) return null;
  final session = ref.watch(authRepositoryProvider);
  return session is RemoteAuthRepository ? _RemotePresence(session) : null;
});

class PresenceNotifier extends Notifier<Map<String, Presence>> {
  @override
  Map<String, Presence> build() {
    // Another account sees other people.
    ref.watch(presenceSourceProvider);
    return const {};
  }

  Future<void> beat({bool active = true}) async {
    final source = ref.read(presenceSourceProvider);
    if (source == null) return;
    final watch = [
      for (final chat in ref.read(chatsProvider).conversations)
        if (!chat.isGroup && chat.username.isNotEmpty) chat.username,
    ].take(200).toList();
    try {
      final seen = await source.beat(active: active, watch: watch);
      if (ref.mounted) state = seen;
    } on Exception {
      // Offline: better nothing than an old « online ».
      if (ref.mounted) state = const {};
    }
  }
}

final presenceProvider =
    NotifierProvider<PresenceNotifier, Map<String, Presence>>(
      PresenceNotifier.new,
    );

/// « Online », or when the person last was. Null when they do not say.
String? presenceText(BuildContext context, Presence? presence, DateTime now) {
  if (presence == null) return null;
  final l10n = AppLocalizations.of(context);
  if (presence.online) return l10n.online;
  final at = presence.lastSeen;
  if (at == null) return null;
  final dates = MaterialLocalizations.of(context);
  final time = dates.formatTimeOfDay(TimeOfDay.fromDateTime(at));
  if (DateUtils.isSameDay(at, now)) return l10n.lastSeenToday(time);
  if (DateUtils.isSameDay(at, DateTime(now.year, now.month, now.day - 1))) {
    return l10n.lastSeenYesterday(time);
  }
  return l10n.lastSeenOn(dates.formatShortMonthDay(at));
}

/// Beats while the application is on screen, and says when it leaves it.
class PresenceBeat extends ConsumerStatefulWidget {
  const PresenceBeat({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<PresenceBeat> createState() => _PresenceBeatState();
}

class _PresenceBeatState extends ConsumerState<PresenceBeat>
    with WidgetsBindingObserver {
  Timer? _timer;
  var _shown = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    _timer?.cancel();
    if (!mounted || ref.read(presenceSourceProvider) == null) return;
    final presence = ref.read(presenceProvider.notifier);
    _timer = Timer.periodic(presenceEvery, (_) => presence.beat());
    unawaited(presence.beat());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // « Inactive » is a permission box or the notification shade: still here.
    if (state == AppLifecycleState.resumed && !_shown) {
      _shown = true;
      _start();
    } else if (_shown &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.detached)) {
      _shown = false;
      _timer?.cancel();
      unawaited(ref.read(presenceProvider.notifier).beat(active: false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Conversations arrive after the first beat: ask about them at once.
    ref.listen(chatsProvider.select((chats) => chats.conversations.length), (
      before,
      after,
    ) {
      if (_shown) unawaited(ref.read(presenceProvider.notifier).beat());
    });
    return widget.child;
  }
}
