import 'package:intl/intl.dart' show NumberFormat;
// Who is close, among those who are looking too.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/network/connection.dart';
import '../../../l10n/app_localizations.dart';
import '../../settings/preferences.dart';
import '../../account/avatars.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import '../data/device_people.dart';
import '../data/finders_repository.dart';
import 'connect_button.dart';

/// Nothing is shared before the button is touched: opening the screen shows
/// what will happen.
class NearbyScreen extends ConsumerStatefulWidget {
  const NearbyScreen({super.key});

  @override
  ConsumerState<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends ConsumerState<NearbyScreen> {
  List<Nearby>? _found;
  var _busy = false;
  var _visible = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final messaging = ref.read(chatsProvider).messaging;
    if (messaging == null) return;
    final kept = await messaging.store.read(nearbyVisibleKey(messaging.userId));
    if (mounted && kept == nearbyVisible) setState(() => _visible = true);
  }

  Future<void> _remember(bool visible) async {
    final messaging = ref.read(chatsProvider).messaging;
    if (mounted) setState(() => _visible = visible);
    if (messaging == null) return;
    await messaging.store.write(
      nearbyVisibleKey(messaging.userId),
      visible ? nearbyVisible : nearbyHidden,
    );
  }

  Future<void> _search() async {
    final phone = ref.read(devicePeopleProvider);
    if (phone == null || _busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    setState(() => _busy = true);
    try {
      switch (await phone.position(precise: false)) {
        case Found(:final place):
          final found = await ref.read(findersProvider).nearby(place);
          if (mounted) setState(() => _found = found);
          await _remember(true);
        case Refused():
          say(l10n.positionRefused);
        case SwitchedOff():
          say(l10n.positionOff);
        case NoFix():
          say(l10n.positionUnknown);
      }
    } on AuthFailure catch (error) {
      say(failureMessage(l10n, error.reason));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hide() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(findersProvider).leaveNearby();
      if (mounted) setState(() => _found = null);
      await _remember(false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.nearbyHidden)));
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final found = _found;
    final phone = ref.watch(devicePeopleProvider);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.nearby),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.m),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            child: Text(phone == null ? l10n.nearbyNoPhone : l10n.nearbyWhy),
          ),
          if (phone != null)
            Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: FilledButton.icon(
                onPressed: _busy ? null : _search,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.near_me),
                label: Text(
                  found == null ? l10n.nearbySearch : l10n.nearbyAgain,
                ),
              ),
            ),
          if (found != null) ...[
            if (found.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Spacing.l),
                child: Text(l10n.nearbyNone, textAlign: TextAlign.center),
              ),
            for (final person in found)
              ListTile(
                key: ValueKey(person.username),
                leading: PersonAvatar(person.username, person.displayName),
                title: Text(
                  person.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '@${person.username} · ${_within(context, ref, person.km)}',
                ),
                trailing: person.link == 'accepted'
                    ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                    : ConnectButton(person.username, link: person.link),
              ),
          ],
          if (_visible || found != null) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
              child: Text(
                l10n.nearbyVisible,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
            TextButton(onPressed: _hide, child: Text(l10n.nearbyStop)),
          ],
        ],
      ),
    );
  }
}

/// How far someone is at most, in the chosen unit.
String _within(BuildContext context, WidgetRef ref, int km) {
  final l10n = AppLocalizations.of(context);
  final unit = ref.watch(preferencesProvider.select((p) => p.distanceUnit));
  final miles = switch (unit) {
    DistanceUnit.miles => true,
    DistanceUnit.kilometres => false,
    // The countries that count in miles.
    DistanceUnit.auto => const {
      'US',
      'GB',
      'LR',
      'MM',
    }.contains(ref.watch(countryProvider).value),
  };
  if (!miles) return l10n.nearbyWithin(km);
  return l10n.nearbyWithinMiles(
    NumberFormat('0.#', l10n.localeName).format(km * 0.621),
  );
}
