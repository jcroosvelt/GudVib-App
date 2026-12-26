import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';

class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(demoModeProvider)) {
      return EmptyState(
        icon: Icons.group_outlined,
        title: l10n.groupsEmptyTitle,
        body: l10n.groupsEmptyBody,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      children: [
        const DemoBanner(),
        Card(
          margin: const EdgeInsets.all(Spacing.m),
          child: ListTile(
            leading: CircleAvatar(
              radius: 24,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              child: const Icon(Icons.group_add),
            ),
            title: Text(
              l10n.createGroup,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(l10n.createGroupHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => comingSoon(context),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
          child: Text(
            l10n.yourGroups,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final group in Demo.chats.where((c) => c.group))
          ListTile(
            leading: Avatar(group.name, group: true),
            title: Text(
              group.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(l10n.memberCount(group.members)),
            trailing: group.pinned
                ? Icon(Icons.push_pin, color: scheme.primary)
                : group.unread > 0
                ? Badge(label: Text('${group.unread}'))
                : null,
            onTap: () => context.push(Routes.chat(group.id)),
          ),
      ],
    );
  }
}
