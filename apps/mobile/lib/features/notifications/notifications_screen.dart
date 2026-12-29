import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../chats/chats_controller.dart';
import '../settings/preferences.dart';
import '../settings/presentation/settings_widgets.dart';

/// Only what really acts today: alerts while the app is open.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    final chats = ref.watch(chatsProvider);
    void set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    Widget option(
      IconData icon,
      String label,
      bool value,
      ValueChanged<bool> change, [
      String? hint,
    ]) => SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 26),
      secondary: Icon(icon),
      title: Text(label),
      subtitle: hint == null ? null : Text(hint),
      value: value,
      onChanged: change,
    );
    final muted = [
      for (final chat in chats.conversations)
        if (prefs.mutedChats.contains(chat.id)) chat,
    ];
    return SectionPage(
      title: l10n.menuNotifications,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Text(l10n.notificationsClosedHint),
            ),
          ),
        ),
        SectionTitle(l10n.notificationsAlerts),
        option(
          Icons.chat_bubble_outline,
          l10n.notifyChats,
          prefs.notifyChats,
          (on) => set(prefs.copyWith(notifyChats: on)),
        ),
        option(
          Icons.groups_outlined,
          l10n.notifyGroups,
          prefs.notifyGroups,
          (on) => set(prefs.copyWith(notifyGroups: on)),
        ),
        option(
          Icons.visibility_outlined,
          l10n.notifyPreview,
          prefs.notifyPreview,
          (on) => set(prefs.copyWith(notifyPreview: on)),
          l10n.notifyPreviewHint,
        ),
        option(
          Icons.vibration,
          l10n.notifyVibrate,
          prefs.notifyVibrate,
          (on) => set(prefs.copyWith(notifyVibrate: on)),
        ),
        SectionTitle(l10n.mutedChats),
        if (muted.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
            child: Text(l10n.mutedChatsHint),
          ),
        for (final chat in muted)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 26),
            leading: const Icon(Icons.notifications_off_outlined),
            title: Text(chat.displayName),
            trailing: TextButton(
              onPressed: () => set(
                prefs.copyWith(
                  mutedChats: [...prefs.mutedChats]..remove(chat.id),
                ),
              ),
              child: Text(l10n.unmute),
            ),
          ),
      ],
    );
  }
}
