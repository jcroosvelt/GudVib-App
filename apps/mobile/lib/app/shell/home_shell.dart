import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'app_menu.dart';
import 'wordmark.dart';

/// Main screen: top bar with the side menu and the four bottom tabs.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final index = navigationShell.currentIndex;
    // Logo on the first tab, the tab name on the others.
    final isHome = index == 0;
    final titles = [null, l10n.tabGroups, l10n.tabStories, l10n.tabCalls];

    return BrandScaffold(
      leading: Builder(
        builder: (context) => Center(
          child: IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: BrandColors.royal,
            ),
            icon: const Icon(Icons.menu),
            tooltip: l10n.menuOpen,
            onPressed: Scaffold.of(context).openDrawer,
          ),
        ),
      ),
      centerTitle: isHome,
      title: isHome ? const _HomeTitle() : Text(titles[index]!),
      drawer: const AppMenu(),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.chat_bubble_outline),
            selectedIcon: const Icon(Icons.chat_bubble),
            label: l10n.tabChats,
          ),
          NavigationDestination(
            icon: const Icon(Icons.group_outlined),
            selectedIcon: const Icon(Icons.group),
            label: l10n.tabGroups,
          ),
          NavigationDestination(
            icon: const Icon(Icons.play_circle_outline),
            selectedIcon: const Icon(Icons.play_circle),
            label: l10n.tabStories,
          ),
          NavigationDestination(
            icon: const Icon(Icons.call_outlined),
            selectedIcon: const Icon(Icons.call),
            label: l10n.tabCalls,
          ),
        ],
      ),
    );
  }
}

class _HomeTitle extends StatelessWidget {
  const _HomeTitle();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Spacing.s),
          child: Image.asset(
            'assets/brand/icon.png',
            width: 36,
            height: 36,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(width: Spacing.s),
        const Flexible(child: Wordmark(color: Colors.white)),
      ],
    );
  }
}
