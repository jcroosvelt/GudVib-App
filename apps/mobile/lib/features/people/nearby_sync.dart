// Once the application has access to the position, those nearby can find this
// account: it is said once, with a way to stay hidden, and from then on the
// position follows the phone. Never asks for the access itself.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../chats/chats_controller.dart';
import 'data/device_people.dart';
import 'data/finders_repository.dart';

/// How often the position given to the others is refreshed, at most.
const _often = Duration(minutes: 5);

class NearbySync extends ConsumerStatefulWidget {
  const NearbySync({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<NearbySync> createState() => _NearbySyncState();
}

class _NearbySyncState extends ConsumerState<NearbySync> {
  // Also when the system's question about the position was just answered.
  late final _back = AppLifecycleListener(onResume: _follow);
  ProviderSubscription<Object?>? _account;
  DateTime? _told;
  var _busy = false;

  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void initState() {
    super.initState();
    _back;
    _account = ref.listenManual(chatsProvider.select((s) => s.messaging), (
      _,
      _,
    ) {
      _told = null;
      _follow();
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _back.dispose();
    _account?.close();
    super.dispose();
  }

  void _follow() => unawaited(_update());

  Future<void> _update() async {
    final messaging = ref.read(chatsProvider).messaging;
    final phone = ref.read(devicePeopleProvider);
    if (messaging == null || phone == null || _busy) return;
    final told = _told;
    if (told != null && DateTime.now().difference(told) < _often) return;
    _busy = true;
    try {
      final key = nearbyVisibleKey(messaging.userId);
      var choice = await messaging.store.read(key);
      if (choice == nearbyHidden) return;
      final fix = await phone.position(precise: false, ask: false);
      if (fix is! Found) return;
      if (choice == null) {
        choice = await _announce();
        if (choice == null) return;
        await messaging.store.write(key, choice);
        if (choice == nearbyHidden) return;
      }
      await ref.read(findersProvider).nearby(fix.place);
      _told = DateTime.now();
    } on Exception {
      // The last position known stays until next time.
    } finally {
      _busy = false;
    }
  }

  /// Null when it could not be shown.
  Future<String?> _announce() async {
    final context = widget.router.routerDelegate.navigatorKey.currentContext;
    if (context == null || !context.mounted) return null;
    final l10n = AppLocalizations.of(context);
    final shown = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.nearby),
        content: SingleChildScrollView(child: Text(l10n.nearbyNowVisible)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.nearbyStayHidden),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (shown == null) return null;
    return shown ? nearbyVisible : nearbyHidden;
  }
}
