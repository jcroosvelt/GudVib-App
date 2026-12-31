// Once someone has looked around them, those nearby can find this account
// until they switch it off in Confidentialité: the position follows the phone.
// Never asks for the access itself.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../chats/chats_controller.dart';
import 'data/device_people.dart';
import 'data/finders_repository.dart';

/// How often the position given to the others is refreshed, at most.
const _often = Duration(minutes: 5);

class NearbySync extends ConsumerStatefulWidget {
  const NearbySync({required this.child, super.key});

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
      if (await messaging.store.read(key) != nearbyVisible) return;
      final fix = await phone.position(precise: false, ask: false);
      if (fix is! Found) return;
      await ref.read(findersProvider).nearby(fix.place);
      _told = DateTime.now();
    } on Exception {
      // The last position known stays until next time.
    } finally {
      _busy = false;
    }
  }
}
