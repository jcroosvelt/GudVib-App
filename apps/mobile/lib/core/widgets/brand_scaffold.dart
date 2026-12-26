import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Screen with a blue header and a rounded content sheet overlapping it.
class BrandScaffold extends StatelessWidget {
  const BrandScaffold({
    super.key,
    required this.title,
    required this.body,
    this.leading,
    this.centerTitle = false,
    this.drawer,
    this.bottomNavigationBar,
  });

  final Widget title;
  final Widget body;
  final Widget? leading;
  final bool centerTitle;
  final Widget? drawer;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gradient = brandGradient(theme.brightness);
    return Scaffold(
      appBar: AppBar(
        leading: leading,
        title: title,
        centerTitle: centerTitle,
        toolbarHeight: 72,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: const SizedBox.expand(),
        ),
      ),
      drawer: drawer,
      bottomNavigationBar: bottomNavigationBar,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: Material(
          color: theme.colorScheme.surface,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(Spacing.l),
          ),
          child: SizedBox.expand(child: body),
        ),
      ),
    );
  }
}
