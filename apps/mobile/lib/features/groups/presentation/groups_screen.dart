import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/story_strip.dart';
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
    const bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      children: [
        const StoryStrip(),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, Spacing.m),
          child: Material(
            color: scheme.surfaceContainerLowest,
            elevation: 2,
            shadowColor: scheme.primary.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(Spacing.m),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                child: const Icon(Icons.groups, size: 30),
              ),
              title: Text(l10n.createGroup, style: bold),
              subtitle: Text(l10n.createGroupHint),
              trailing: Icon(Icons.chevron_right, color: scheme.primary),
              onTap: () => comingSoon(context),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Spacing.m, 0, Spacing.m, 4),
          child: Text(l10n.yourGroups, style: bold.copyWith(fontSize: 15)),
        ),
        for (final group in Demo.groups)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 22,
              vertical: 6,
            ),
            leading: Avatar(group.name, group: true),
            title: Text(group.name, style: bold),
            subtitle: Text(
              l10n.memberCount(group.members),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            trailing: group.pinned
                ? Icon(
                    Icons.push_pin,
                    color: scheme.primary,
                    semanticLabel: l10n.pinned,
                  )
                : group.unread > 0
                ? Badge(
                    largeSize: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    backgroundColor: const Color(0xFFD92D3A),
                    label: Text('${group.unread}'),
                  )
                : null,
            onTap: () => context.push(Routes.chat(group.id)),
          ),
      ],
    );
  }
}
