import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/shell/brand_nav_bar.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/auth_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final name = auth is SignedIn ? auth.account.displayName : Demo.myName;
    final username = auth is SignedIn ? '@${auth.account.username}' : '';
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    const bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);

    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(value, style: bold),
          Text(label, style: muted),
        ],
      ),
    );
    final divider = SizedBox(
      height: 32,
      child: VerticalDivider(color: scheme.outlineVariant, width: 1),
    );

    Widget tab(int index, String label) => Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = index),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: _tab == index ? scheme.primary : scheme.outlineVariant,
                width: _tab == index ? 2.5 : 1,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: _tab == index ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );

    Widget info(IconData icon, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: muted)),
        ],
      ),
    );

    return Scaffold(
      bottomNavigationBar: BrandNavBar(
        index: null,
        onSelected: (i) => context.go(
          const [Routes.chats, Routes.groups, Routes.stories, Routes.calls][i],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          SizedBox(
            height: 250,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 200,
                  child: Image.asset(
                    'assets/demo/cover.jpg',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 150,
                  height: 52,
                  child: CustomPaint(painter: _CoverWave(scheme.surface)),
                ),
                const Positioned(
                  left: Spacing.s,
                  top: Spacing.s,
                  child: SafeArea(
                    child: BackButton(
                      color: Colors.white,
                      style: ButtonStyle(
                        backgroundColor: WidgetStatePropertyAll(Colors.black38),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Center(
                    child: Stack(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLowest,
                            shape: BoxShape.circle,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Avatar(Demo.myName, radius: 62),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: IconButton.filled(
                            tooltip: l10n.changePhoto,
                            icon: const Icon(Icons.photo_camera, size: 20),
                            onPressed: () => comingSoon(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            style: bold.copyWith(fontSize: 21),
          ),
          Text(username, textAlign: TextAlign.center, style: muted),
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 12, 40, Spacing.m),
            child: Text(
              auth is SignedIn ? auth.account.bio ?? Demo.myBio : Demo.myBio,
              textAlign: TextAlign.center,
              style: muted.copyWith(fontSize: 14),
            ),
          ),
          Row(
            children: [
              stat('2.4K', l10n.followers),
              divider,
              stat('586', l10n.following),
              divider,
              stat('124', l10n.friends),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, Spacing.m, 20, Spacing.s),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                backgroundColor: scheme.surfaceContainerHigh,
                foregroundColor: scheme.onSurface,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: () => context.push(Routes.editProfile),
              icon: Icon(Icons.edit, color: scheme.primary),
              label: Text(l10n.editProfile),
            ),
          ),
          Row(children: [tab(0, l10n.about), tab(1, l10n.media)]),
          if (_tab == 0) ...[
            info(Icons.location_on, 'Ville de démonstration'),
            info(Icons.event, l10n.memberSince),
          ] else
            Padding(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Text(
                l10n.noMedia,
                textAlign: TextAlign.center,
                style: muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _CoverWave extends CustomPainter {
  const _CoverWave(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..cubicTo(w * 0.2, h, w * 0.25, 0, w * 0.5, 0)
        ..cubicTo(w * 0.75, 0, w * 0.8, h, w, h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CoverWave oldDelegate) => oldDelegate.color != color;
}
