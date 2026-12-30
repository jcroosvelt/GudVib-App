import 'package:material_ui/material_ui.dart';

import '../../core/widgets/brand_icons.dart';
import '../../l10n/app_localizations.dart';

/// The four tabs of the specification: icons alone. Their names stay for
/// screen readers and on a long press.
class BrandNavBar extends StatelessWidget {
  const BrandNavBar({
    super.key,
    required this.index,
    required this.onSelected,
    this.news = 0,
  });

  /// Unread conversations and connection requests, on the first tab.
  final int news;

  /// Null on screens that belong to no tab (profile, settings).
  final int? index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final bar = NavigationBar(
      height: 60,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
      selectedIndex: index ?? 0,
      onDestinationSelected: onSelected,
      destinations: [
        for (final (icon, label) in [
          (
            Badge(
              isLabelVisible: news > 0,
              label: Text(news > 99 ? '99+' : '$news'),
              child: const TabIcon(TabGlyph.chats),
            ),
            l10n.tabChats,
          ),
          (const TabIcon(TabGlyph.spaces), l10n.tabSpaces),
          (const TabIcon(TabGlyph.statuses), l10n.tabStories),
          (const TabIcon(TabGlyph.calls), l10n.tabCalls),
        ])
          NavigationDestination(icon: icon, label: label),
      ],
    );
    final line = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.6),
        ),
      ),
      child: bar,
    );
    if (index != null) return line;
    // No tab is highlighted: paint the "selected" one like the others.
    final muted = theme.colorScheme.onSurfaceVariant;
    return Theme(
      data: theme.copyWith(
        navigationBarTheme: theme.navigationBarTheme.copyWith(
          iconTheme: WidgetStatePropertyAll(
            IconThemeData(color: muted, size: 29),
          ),
        ),
      ),
      child: line,
    );
  }
}
