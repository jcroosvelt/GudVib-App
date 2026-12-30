// A position in a conversation: asked, confirmed, then shown to be opened.
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/device_people.dart';

/// Finds the phone and asks before anything leaves. Null when given up.
Future<Place?> askPosition(BuildContext context, DevicePeople phone) async {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<Place>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) => _Ask(phone.position(precise: true), l10n),
  );
}

class _Ask extends StatelessWidget {
  const _Ask(this.fix, this.l10n);

  final Future<Fix> fix;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.m, 0, Spacing.m, Spacing.m),
      child: FutureBuilder<Fix>(
        future: fix,
        builder: (context, snapshot) {
          final found = snapshot.data;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.s,
            children: switch (found) {
              null => [const Center(child: CircularProgressIndicator())],
              Found(:final place) => [
                Text(
                  l10n.positionAsk,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.location_on),
                  title: Text(place.coordinates),
                  trailing: TextButton(
                    onPressed: () => _open(place),
                    child: Text(l10n.positionMap),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, place),
                  icon: const Icon(Icons.send),
                  label: Text(l10n.positionSend),
                ),
              ],
              Refused() => [Text(l10n.positionRefused)],
              SwitchedOff() => [Text(l10n.positionOff)],
              NoFix() => [Text(l10n.positionUnknown)],
            },
          );
        },
      ),
    ),
  );
}

Future<void> _open(Place place) =>
    launchUrl(place.map, mode: LaunchMode.externalApplication);

class PlaceCard extends StatelessWidget {
  const PlaceCard(this.place, {required this.mine, super.key});

  final Place place;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final color = mine ? scheme.onPrimary : scheme.onSurface;
    return InkWell(
      onTap: () => _open(place),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Icon(Icons.location_on, size: 34, color: color),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.position,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    place.coordinates,
                    style: TextStyle(color: color, fontSize: 12),
                  ),
                  Text(
                    l10n.positionMap,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      decoration: TextDecoration.underline,
                      decorationColor: color,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
