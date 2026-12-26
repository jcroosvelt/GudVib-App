import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';

class CallsScreen extends ConsumerWidget {
  const CallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(demoModeProvider)) {
      return EmptyState(
        icon: Icons.call_outlined,
        title: l10n.callsEmptyTitle,
        body: l10n.callsEmptyBody,
      );
    }
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      children: [
        const DemoBanner(),
        const SizedBox(height: Spacing.l),
        Icon(Icons.phone_in_talk, size: 96, color: primary),
        const SizedBox(height: Spacing.m),
        Text(
          l10n.stayConnected,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.xl,
            vertical: Spacing.s,
          ),
          child: Text(l10n.stayConnectedBody, textAlign: TextAlign.center),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.xl,
            vertical: Spacing.s,
          ),
          child: FilledButton.icon(
            onPressed: () => comingSoon(context),
            icon: const Icon(Icons.call),
            label: Text(l10n.newCall),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Spacing.m),
          child: Text(l10n.recentCalls, style: theme.textTheme.titleSmall),
        ),
        for (final call in Demo.calls)
          ListTile(
            leading: Avatar(call.name, group: call.name.startsWith('Groupe')),
            title: Text(
              call.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(call.when),
            trailing: IconButton(
              tooltip: call.video ? l10n.videoCall : l10n.audioCall,
              color: primary,
              icon: Icon(call.video ? Icons.videocam : Icons.call),
              onPressed: () => comingSoon(context),
            ),
          ),
      ],
    );
  }
}
