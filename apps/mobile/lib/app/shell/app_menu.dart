import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/avatar.dart';
import '../../demo/demo_data.dart';
import '../../core/widgets/menu_font.dart';
import '../../demo/demo_mode.dart';
import '../../features/account/avatars.dart';
import '../../features/contacts/presentation/invite_sheet.dart';
import '../../features/settings/presentation/accounts_sheet.dart';
import '../../features/settings/presentation/section_screens.dart';
import '../../features/settings/presentation/settings_widgets.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import '../../features/admin/admin_repository.dart';
import '../../features/admin/admin_screen.dart';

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

    void open(String route) {
      Scaffold.of(context).closeDrawer();
      context.push(route);
    }

    void section(Widget screen) {
      openSection(context, screen);
      Scaffold.of(context).closeDrawer();
    }

    // The menu and the settings are one list: everything shows at a touch.
    Widget tile(
      IconData icon,
      String label,
      VoidCallback onTap, [
      Color? color,
    ]) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22),
      dense: true,
      visualDensity: VisualDensity.compact,
      minTileHeight: 45,
      horizontalTitleGap: 16,
      iconColor: color ?? theme.colorScheme.onSurfaceVariant,
      textColor: color ?? theme.colorScheme.onSurface,
      leading: Icon(icon, size: 23),
      title: Text(
        label,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
      ),
      onTap: onTap,
    );

    return Drawer(
      width: math.min(304, MediaQuery.sizeOf(context).width * 0.82),
      child: MenuFont(
        child: Stack(
          children: [
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 44,
              child: CustomPaint(painter: _Waves(top: false)),
            ),
            ListView(
              padding: const EdgeInsets.only(bottom: Spacing.s),
              children: [
                _Header(
                  account: account,
                  demo: demo,
                  onTap: () => open(Routes.profile),
                ),
                if (ref.watch(isAdminProvider).value ?? false) ...[
                  tile(
                    Icons.admin_panel_settings_outlined,
                    l10n.administration,
                    () => section(const AdminScreen()),
                    theme.colorScheme.primary,
                  ),
                  const Divider(height: 8, indent: 22, endIndent: 22),
                ],
                tile(
                  Icons.person_outline,
                  l10n.account,
                  () => section(const AccountSection()),
                ),
                tile(
                  Icons.lock_outline,
                  l10n.privacySecurity,
                  () => section(const PrivacySection()),
                ),
                tile(
                  Icons.notifications_none,
                  l10n.menuNotifications,
                  () => demo
                      ? section(const NotificationsSection())
                      : open(Routes.notifications),
                ),
                tile(
                  Icons.chat_bubble_outline,
                  l10n.tabChats,
                  () => section(const ChatsSection()),
                ),
                tile(
                  Icons.palette_outlined,
                  l10n.appearance,
                  () => section(const AppearanceSection()),
                ),
                tile(
                  Icons.language,
                  l10n.language,
                  () => section(const LanguageSection()),
                ),
                tile(
                  Icons.sd_storage_outlined,
                  l10n.menuStorage,
                  () => demo
                      ? section(const DataSection())
                      : open(Routes.storage),
                ),
                tile(
                  Icons.desktop_windows_outlined,
                  l10n.menuDevices,
                  () => open(Routes.devices),
                ),
                if (demo)
                  tile(
                    Icons.family_restroom,
                    'Contrôle parental',
                    () => section(const ParentalSection()),
                  ),
                tile(
                  Icons.accessibility_new,
                  l10n.accessibility,
                  () => section(const AccessibilitySection()),
                ),
                tile(Icons.person_add_alt, l10n.invite, () {
                  invite(context, ref);
                  Scaffold.of(context).closeDrawer();
                }),
                tile(
                  Icons.workspace_premium_outlined,
                  l10n.subscription,
                  () => open(Routes.subscription),
                ),
                tile(
                  Icons.help_outline,
                  l10n.menuHelp,
                  () => open(Routes.help),
                ),
                tile(
                  Icons.info_outline,
                  l10n.menuAbout,
                  () => open(Routes.about),
                ),
                const Divider(height: 8, indent: 22, endIndent: 22),
                // Signing out is under « Compte ».
                tile(
                  Icons.switch_account,
                  l10n.switchAccount,
                  () => showAccounts(context, ref),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.account,
    required this.onTap,
    required this.demo,
  });

  final bool demo;
  final Account? account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final account = this.account;
    return CustomPaint(
      painter: const _Waves(top: true),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(top: Spacing.m, bottom: Spacing.s),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
            horizontalTitleGap: 14,
            onTap: onTap,
            leading: DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(2),
                // The demo portrait stands for any demo account.
                child: demo
                    ? const Avatar(Demo.myName, radius: 25, online: true)
                    : PersonAvatar(
                        account?.username ?? '',
                        account?.displayName ?? 'GudVib',
                        radius: 25,
                      ),
              ),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account?.displayName ?? 'GudVib',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (account != null)
                  Text(
                    '@${account.username}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            subtitle: Text(
              AppLocalizations.of(context).menuProfile,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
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
