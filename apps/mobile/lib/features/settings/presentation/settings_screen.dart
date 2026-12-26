import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/shell/brand_nav_bar.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/pin_screen.dart';
import '../../lock/app_lock.dart';
import '../../lock/biometrics.dart';
import '../../lock/lock_screen.dart';
import '../../preview/preview_screens.dart';
import '../language.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final demo = ref.watch(demoModeProvider);

    Future<void> manageLock() async {
      if (!ref.read(lockProvider).hasPin) {
        await choosePin(context, ref);
        return;
      }
      if (!await askPin(context, ref) || !context.mounted) return;
      final canScan = await ref.read(biometricsProvider).available();
      if (!context.mounted) return;
      final change = await showDialog<bool>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.appLock),
          children: [
            if (canScan)
              SwitchListTile(
                title: Text(l10n.biometric),
                value: ref.read(lockProvider).biometric,
                onChanged: (on) async {
                  await ref.read(lockProvider.notifier).setBiometric(on);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ListTile(
              title: Text(l10n.changePin),
              onTap: () => Navigator.pop(context, true),
            ),
            ListTile(
              title: Text(l10n.removeLock),
              onTap: () => Navigator.pop(context, false),
            ),
          ],
        ),
      );
      if (change == null || !context.mounted) return;
      change
          ? await choosePin(context, ref)
          : await ref.read(lockProvider.notifier).remove();
    }

    Future<void> chooseLanguage() async {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.language),
          children: [
            for (final entry in {'': l10n.systemLanguage, ...languages}.entries)
              ListTile(
                title: Text(entry.value),
                onTap: () => Navigator.pop(context, entry.key),
              ),
          ],
        ),
      );
      if (choice == null) return;
      await ref
          .read(languageProvider.notifier)
          .choose(choice.isEmpty ? null : choice);
    }

    Widget row(
      IconData icon,
      String label, [
      String? route,
      VoidCallback? action,
    ]) {
      final onTap =
          action ??
          (route != null
              ? () => context.push(route)
              : demo
              ? () => comingSoon(context)
              : null);
      return ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 26),
        horizontalTitleGap: 22,
        iconColor: scheme.onSurface,
        textColor: scheme.onSurface,
        enabled: onTap != null,
        leading: Icon(icon, size: 25),
        title: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
    }

    return BrandScaffold(
      leading: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: const Icon(Icons.arrow_back_ios_new),
        onPressed: () => context.pop(),
      ),
      title: Text(l10n.menuSettings),
      actions: [
        if (demo)
          IconButton(
            tooltip: l10n.search,
            icon: const Icon(Icons.search, size: 28),
            onPressed: () => comingSoon(context),
          ),
        const SizedBox(width: Spacing.s),
      ],
      bottomNavigationBar: BrandNavBar(
        index: null,
        onSelected: (i) => context.go(
          const [Routes.chats, Routes.groups, Routes.stories, Routes.calls][i],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          if (demo)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, Spacing.s),
              child: Material(
                color: scheme.surfaceContainerLowest,
                elevation: 2,
                shadowColor: scheme.primary.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(Spacing.m),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  leading: const Avatar(Demo.myName, radius: 26),
                  title: Text(
                    l10n.menuProfile,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(l10n.manageProfile),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.profile),
                ),
              ),
            ),
          row(Icons.person_outline, l10n.account, Routes.editProfile),
          row(Icons.lock, l10n.menuPrivacy, Routes.privacy),
          row(Icons.notifications, l10n.menuNotifications),
          row(Icons.contrast, l10n.appearance),
          row(Icons.language, l10n.language, null, chooseLanguage),
          if (!demo) row(Icons.password, l10n.appLock, null, manageLock),
          if (!demo)
            row(
              Icons.verified_user,
              l10n.twoFactor,
              null,
              () => changeAccountPin(context, ref),
            ),
          if (demo)
            for (final (icon, label, screen) in const [
              (Icons.perm_media, 'Médias partagés', SharedMediaPreview()),
              (Icons.campaign, 'Listes de diffusion', BroadcastPreview()),
              (Icons.switch_account, 'Mes comptes', AccountSwitcherPreview()),
            ])
              row(icon, label, null, () => openPreview(context, screen)),
          row(Icons.sd_storage, l10n.menuStorage, demo ? null : Routes.storage),
          if (!demo) row(Icons.star_outline, l10n.favorites, Routes.favorites),
          row(Icons.desktop_windows_outlined, l10n.menuDevices, Routes.devices),
          // Required by the specification, moved here from the menu.
          row(Icons.shield_outlined, l10n.menuSecurity, Routes.security),
          const Divider(indent: Spacing.m, endIndent: Spacing.m),
          row(Icons.help_outline, l10n.menuHelp),
          row(Icons.flag_outlined, l10n.menuReport),
          row(Icons.info_outline, l10n.menuAbout, Routes.about),
        ],
      ),
    );
  }
}
