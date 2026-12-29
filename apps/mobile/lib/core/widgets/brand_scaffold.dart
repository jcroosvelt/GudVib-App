import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Screen with a blue header and a light content sheet overlapping it.
class BrandScaffold extends StatelessWidget {
  const BrandScaffold({
    super.key,
    required this.title,
    required this.body,
    this.leading,
    this.actions,
    this.centerTitle = false,
    this.wave = false,
    this.drawer,
    this.floatingActionButton,
    this.bottomNavigationBar,
  });

  final Widget title;
  final Widget body;
  final Widget? leading;
  final List<Widget>? actions;
  final bool centerTitle;

  /// Curved top edge of the sheet instead of rounded corners.
  final bool wave;
  final Widget? drawer;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gradient = brandGradient(theme.brightness);
    final sheet = Material(
      color: theme.colorScheme.surface,
      child: SizedBox.expand(child: body),
    );
    return Scaffold(
      appBar: AppBar(
        leading: leading,
        automaticallyImplyLeading: leading == null && drawer == null,
        title: title,
        actions: actions,
        centerTitle: centerTitle,
        titleSpacing: leading == null && drawer != null ? 24 : null,
        toolbarHeight: 72,
        foregroundColor: Colors.white,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 23,
        ),
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: const SizedBox.expand(),
        ),
      ),
      drawer: drawer,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: gradient),
        child: wave
            ? ClipPath(clipper: const _WaveTop(), child: sheet)
            : ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(Spacing.l),
                ),
                child: sheet,
              ),
      ),
    );
  }
}

class _WaveTop extends CustomClipper<Path> {
  const _WaveTop();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 14)
    ..cubicTo(size.width * 0.3, 40, size.width * 0.65, -14, size.width, 22)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_WaveTop oldClipper) => false;
}
