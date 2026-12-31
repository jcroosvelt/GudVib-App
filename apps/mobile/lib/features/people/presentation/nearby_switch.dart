// Whether those nearby can find this account. On unless switched off; nothing
// is given before the person first looks around them or turns it on.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import '../data/device_people.dart';
import '../data/finders_repository.dart';

class NearbySwitch extends ConsumerStatefulWidget {
  const NearbySwitch({super.key});

  @override
  ConsumerState<NearbySwitch> createState() => _NearbySwitchState();
}

class _NearbySwitchState extends ConsumerState<NearbySwitch> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final messaging = ref.read(chatsProvider).messaging;
    if (messaging == null) return;
    final kept = await messaging.store.read(nearbyVisibleKey(messaging.userId));
    if (mounted) setState(() => _on = kept != nearbyHidden);
  }

  Future<void> _change(bool on) async {
    final messaging = ref.read(chatsProvider).messaging;
    if (messaging == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final finders = ref.read(findersProvider);
    final phone = ref.read(devicePeopleProvider);
    try {
      if (!on) await finders.leaveNearby();
      await messaging.store.write(
        nearbyVisibleKey(messaging.userId),
        on ? nearbyVisible : nearbyHidden,
      );
      if (mounted) setState(() => _on = on);
      // At once if the phone already lets the position be read.
      if (on) {
        final fix = await phone?.position(precise: false, ask: false);
        if (fix is Found) await finders.nearby(fix.place);
      }
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final on = _on;
    if (on == null || ref.watch(devicePeopleProvider) == null) {
      return const SizedBox.shrink();
    }
    return SwitchListTile(
      title: Text(l10n.nearbyFindMe),
      subtitle: Text(l10n.nearbyFindMeHint),
      value: on,
      onChanged: _change,
    );
  }
}
