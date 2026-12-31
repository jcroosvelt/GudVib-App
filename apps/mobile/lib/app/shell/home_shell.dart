import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/contacts/requests.dart';
import '../../features/chats/chats_controller.dart';
import '../../features/premium/premium.dart';
import '../../features/settings/preferences.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/coming_soon.dart';
import '../../demo/demo_mode.dart';
import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import 'app_menu.dart';
import 'brand_nav_bar.dart';

/// Main screen: header of the current tab, side menu and the four tabs.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final demo = ref.watch(demoModeProvider);
    final prefs = ref.watch(preferencesProvider);
    final index = navigationShell.currentIndex;
    // Asked for as soon as the application opens: every Premium limit and
    // choice depends on it, not only the subscription screen.
    ref.watch(premiumProvider.select((premium) => premium.value?.active));

    // Header buttons of features that do not exist yet: demo mode only.
    Widget button(IconData icon, String tooltip) => IconButton(
      icon: Icon(icon, size: 28),
      tooltip: tooltip,
      onPressed: () => comingSoon(context),
    );

    final search = button(Icons.search, l10n.search);
    // Outside the demo, the search finds people, groups and channels.
    final actions = !demo
        ? [
            if (index == 0)
              IconButton(
                icon: const Icon(Icons.search, size: 28),
                tooltip: l10n.search,
                onPressed: () => context.push(Routes.people),
              ),
            if (index == 1)
              IconButton(
                icon: const Icon(Icons.group_add, size: 28),
                tooltip: l10n.createGroup,
                onPressed: () => context.push(Routes.newGroup),
              ),
            const SizedBox(width: Spacing.s),
          ]
        : [
            switch (index) {
              1 => button(Icons.add, l10n.createGroup),
              2 => button(Icons.photo_camera, l10n.camera),
              _ => search,
            },
            const SizedBox(width: Spacing.s),
          ];

    return BrandScaffold(
      wave: index == 3,
      centerTitle: index == 0,
      leading: switch (index) {
        // The menu button is on the first tab, as in the mock-ups; on the
        // others the menu opens with a swipe from the edge.
        0 => Builder(
          builder: (context) => Center(
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: BrandColors.royal,
              ),
              icon: const Icon(Icons.menu, size: 26),
              tooltip: l10n.menuOpen,
              onPressed: Scaffold.of(context).openDrawer,
            ),
          ),
        ),
        3 => const Center(
          child: CircleAvatar(
            backgroundColor: Colors.white24,
            foregroundColor: Colors.white,
            child: Icon(Icons.phone_in_talk, size: 22),
          ),
        ),
        _ => null,
      },
      actions: actions,
      title: index == 0
          ? const _HomeTitle()
          : Text([l10n.tabSpaces, l10n.tabStories, l10n.tabCalls][index - 1]),
      drawer: const AppMenu(),
      body: navigationShell,
      bottomNavigationBar: BrandNavBar(
        index: index,
        news: !prefs.badgeShown
            ? 0
            : (ref.watch(requestsProvider).value?.length ?? 0) +
                  ref.watch(
                    chatsProvider.select(
                      (s) => prefs.badgeOf([
                        for (final c in s.conversations)
                          if (!c.isGroup && !c.archived)
                            (
                              unread: c.unread,
                              muted: prefs.mutedChats.contains(c.id),
                            ),
                      ]),
                    ),
                  ),
        onSelected: (i) =>
            navigationShell.goBranch(i, initialLocation: i == index),
      ),
    );
  }
}

/// The app mark alone, without the name, as the owner asked.
class _HomeTitle extends StatelessWidget {
  const _HomeTitle();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/mark.png',
      width: 52,
      height: 52,
      semanticLabel: 'GudVib',
    );
  }
}
