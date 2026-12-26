import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import 'account_repository.dart';
import 'loaded_body.dart';

/// Recent activity on the account, to spot a sign-in that is not one's own.
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    String label(String code) => switch (code) {
      'auth.signed_in' => l10n.eventSignedIn,
      'auth.refresh_reused' => l10n.eventReused,
      'device.added' => l10n.eventDeviceAdded,
      'device.revoked' => l10n.eventDeviceRevoked,
      _ => code,
    };
    return BrandScaffold(
      title: Text(l10n.menuSecurity),
      body: LoadedBody<List<SecurityEvent>>(
        load: () => ref.read(accountRepositoryProvider).securityEvents(),
        builder: (context, events) => ListView(
          padding: const EdgeInsets.symmetric(vertical: Spacing.m),
          children: [
            ListTile(
              leading: const Icon(Icons.devices),
              title: Text(l10n.menuDevices),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.devices),
            ),
            const Divider(),
            ListTile(
              title: Text(
                l10n.recentActivity,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            for (final event in events)
              ListTile(
                dense: true,
                title: Text(label(event.code)),
                subtitle: Text(
                  '${dates.formatMediumDate(event.at.toLocal())} · '
                  '${TimeOfDay.fromDateTime(event.at.toLocal()).format(context)}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
