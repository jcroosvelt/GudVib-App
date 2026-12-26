import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/avatar.dart';
import '../../core/widgets/brand_icons.dart';
import '../../core/widgets/coming_soon.dart';
import '../../demo/demo_data.dart';
import '../../demo/demo_mode.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/app_theme.dart';

/// Side menu of the mock-ups. Security, devices, storage and reporting are
/// reached through the settings. Outside demo mode, an entry without a screen
/// is disabled: no button may pretend to work.
class AppMenu extends ConsumerWidget {
  const AppMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(demoModeProvider);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);
    final account = auth is SignedIn ? auth.account : null;
    final danger = theme.colorScheme.error;

    final entries = <({IconData icon, String label, String? route})>[
      (
        icon: Icons.account_circle,
        label: l10n.menuProfile,
        route: demo ? Routes.profile : Routes.editProfile,
      ),
      (icon: Icons.lock, label: l10n.menuPrivacy, route: Routes.privacy),
      (icon: Icons.settings, label: l10n.menuSettings, route: Routes.settings),
      (icon: Icons.notifications, label: l10n.menuNotifications, route: null),
      (icon: Icons.help_outline, label: l10n.menuHelp, route: null),
      (icon: Icons.info_outline, label: l10n.menuAbout, route: Routes.about),
    ];

    void open(String route) {
      Scaffold.of(context).closeDrawer();
      context.push(route);
    }

    Widget tile(
      IconData icon,
      String label,
      VoidCallback? onTap, [
      Color? color,
    ]) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.l),
      visualDensity: const VisualDensity(vertical: -1),
      horizontalTitleGap: 20,
      iconColor: color ?? theme.colorScheme.onSurface,
      textColor: color ?? theme.colorScheme.onSurface,
      leading: Icon(icon, size: 26),
      title: Text(
        label,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      enabled: onTap != null,
      onTap: onTap,
    );

    return Drawer(
      width: math.min(304, MediaQuery.sizeOf(context).width * 0.78),
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 80,
            child: CustomPaint(painter: _Waves(top: false)),
          ),
          ListView(
            padding: const EdgeInsets.only(bottom: 80),
            children: [
              _Header(
                account: account,
                onTap: demo ? () => open(Routes.profile) : null,
              ),
              if (demo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.m,
                    Spacing.m,
                    Spacing.m,
                    Spacing.s,
                  ),
                  child: Material(
                    color: BrandColors.royal,
                    borderRadius: BorderRadius.circular(Spacing.m),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      iconColor: Colors.white,
                      textColor: Colors.white,
                      leading: const CrownIcon(),
                      title: Text(
                        l10n.premium,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        l10n.premiumHint,
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => comingSoon(context),
                    ),
                  ),
                ),
              for (final entry in entries)
                tile(
                  entry.icon,
                  entry.label,
                  entry.route != null
                      ? () => open(entry.route!)
                      : demo
                      ? () => comingSoon(context)
                      : null,
                ),
              const Divider(indent: Spacing.l, endIndent: Spacing.l),
              tile(
                Icons.logout,
                l10n.menuSignOut,
                ref.read(authProvider.notifier).signOut,
                danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.account, required this.onTap});

  final Account? account;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = this.account;
    return CustomPaint(
      painter: const _Waves(top: true),
      child: SafeArea(
        bottom: false,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, Spacing.m, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    // The demo portrait stands for any demo account.
                    child: Avatar(
                      onTap != null
                          ? Demo.myName
                          : account?.displayName ?? 'GudVib',
                      radius: 40,
                      online: true,
                    ),
                  ),
                ),
                const SizedBox(height: Spacing.m),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            account?.displayName ?? 'GudVib',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (account != null)
                            Text(
                              '@${account.username}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (onTap != null) const Icon(Icons.chevron_right),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The pale blue waves at the top and bottom of the menu.
class _Waves extends CustomPainter {
  const _Waves({required this.top});

  final bool top;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final paint = Paint()..color = const Color(0x553D7BFF);
    final soft = Paint()..color = const Color(0x2E3D7BFF);
    if (top) {
      final h = math.min(size.height, 130.0);
      canvas.drawPath(
        Path()
          ..lineTo(0, h * 0.95)
          ..cubicTo(w * 0.3, h * 0.55, w * 0.6, h * 1.05, w, h * 0.5)
          ..lineTo(w, 0)
          ..close(),
        soft,
      );
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.35, 0)
          ..cubicTo(w * 0.55, h * 0.55, w * 0.8, h * 0.2, w, h * 0.45)
          ..lineTo(w, 0)
          ..close(),
        soft,
      );
    } else {
      final h = size.height;
      canvas.drawPath(
        Path()
          ..moveTo(0, h * 0.35)
          ..cubicTo(w * 0.3, 0, w * 0.6, h * 0.85, w, h * 0.3)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        soft,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, h * 0.8)
          ..cubicTo(w * 0.35, h * 0.35, w * 0.65, h, w, h * 0.55)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Waves oldDelegate) => oldDelegate.top != top;
}
