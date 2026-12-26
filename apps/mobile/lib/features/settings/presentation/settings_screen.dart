import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/shell/brand_nav_bar.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/auth_controller.dart';
import '../language.dart';
import 'section_screens.dart';
import 'settings_widgets.dart';

/// The settings, in the sections the owner asked for. A section or a line
/// that nothing answers yet only shows in the demo.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final demo = ref.watch(demoModeProvider);

    void open(Widget screen) => openSection(context, screen);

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

    /// Copies an invitation: no phone number, only the username.
    Future<void> invite() async {
      final state = ref.read(authProvider);
      final name = state is SignedIn ? state.account.username : 'gudvib';
      final messenger = ScaffoldMessenger.of(context);
      await Clipboard.setData(ClipboardData(text: l10n.inviteText(name)));
      messenger.showSnackBar(SnackBar(content: Text(l10n.copied)));
    }

    Widget row(IconData icon, String label, VoidCallback onTap) =>
        SettingsRow(icon: icon, label: label, onTap: onTap);

    return BrandScaffold(
      leading: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: const Icon(Icons.arrow_back_ios_new),
        onPressed: () => context.pop(),
      ),
      title: Text(l10n.menuSettings),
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
          row(
            Icons.person_outline,
            l10n.account,
            () => open(const AccountSection()),
          ),
          row(
            Icons.chat_bubble_outline,
            l10n.tabChats,
            () => open(const ChatsSection()),
          ),
          row(
            Icons.lock,
            l10n.privacySecurity,
            () => open(const PrivacySection()),
          ),
          if (demo)
            row(
              Icons.notifications,
              l10n.menuNotifications,
              () => open(const NotificationsSection()),
            ),
          row(
            Icons.data_usage,
            l10n.dataStorage,
            () => open(const DataSection()),
          ),
          row(
            Icons.desktop_windows_outlined,
            l10n.menuDevices,
            () => context.push(Routes.devices),
          ),
          row(Icons.language, l10n.language, chooseLanguage),
          if (demo)
            row(
              Icons.family_restroom,
              'Contrôle parental',
              () => open(const ParentalSection()),
            ),
          row(
            Icons.accessibility_new,
            l10n.accessibility,
            () => open(const AccessibilitySection()),
          ),
          row(Icons.person_add_alt, l10n.invite, invite),
          row(
            Icons.help_outline,
            l10n.menuHelp,
            () => open(const SupportSection()),
          ),
        ],
      ),
    );
  }
}
