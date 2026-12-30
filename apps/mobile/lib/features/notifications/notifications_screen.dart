import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../calls/data/call_tone.dart';
import '../chats/chats_controller.dart';
import '../settings/preferences.dart';
import '../settings/presentation/settings_widgets.dart';
import 'background_row.dart';

/// Only what really acts: alerts, their sounds, and reception when closed.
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
    Widget sound(
      String label,
      int value,
      List<String> names,
      Future<void> Function(int) play,
      ValueChanged<int> change,
    ) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 26),
      leading: const Icon(Icons.music_note_outlined),
      title: Text(label),
      trailing: DropdownButton<int>(
        value: value.clamp(0, names.length),
        underline: const SizedBox(),
        items: [
          DropdownMenuItem(value: 0, child: Text(l10n.soundNone)),
          for (final (i, name) in names.indexed)
            DropdownMenuItem(value: i + 1, child: Text(name)),
        ],
        onChanged: (chosen) {
          if (chosen == null) return;
          change(chosen);
          play(chosen);
        },
      ),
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
        const BackgroundRow(),
        SectionTitle(l10n.tabChats),
        option(
          Icons.chat_bubble_outline,
          l10n.notifyChats,
          prefs.notifyChats,
          (on) => set(prefs.copyWith(notifyChats: on)),
        ),
        sound(
          l10n.messageSound,
          prefs.toneChats,
          messageToneNames,
          playMessageTone,
          (tone) => set(prefs.copyWith(toneChats: tone)),
        ),
        option(
          Icons.vibration,
          l10n.notifyVibrate,
          prefs.notifyVibrate,
          (on) => set(prefs.copyWith(notifyVibrate: on)),
        ),
        SectionTitle(l10n.tabGroups),
        option(
          Icons.groups_outlined,
          l10n.notifyGroups,
          prefs.notifyGroups,
          (on) => set(prefs.copyWith(notifyGroups: on)),
        ),
        sound(
          l10n.messageSound,
          prefs.toneGroups,
          messageToneNames,
          playMessageTone,
          (tone) => set(prefs.copyWith(toneGroups: tone)),
        ),
        option(
          Icons.vibration,
          l10n.notifyVibrate,
          prefs.vibrateGroups,
          (on) => set(prefs.copyWith(vibrateGroups: on)),
        ),
        SectionTitle(l10n.tabCalls),
        sound(
          l10n.callSound,
          prefs.ringtone,
          ringtoneNames,
          previewRingtone,
          (tone) => set(prefs.copyWith(ringtone: tone)),
        ),
        option(
          Icons.vibration,
          l10n.notifyVibrate,
          prefs.vibrateCalls,
          (on) => set(prefs.copyWith(vibrateCalls: on)),
        ),
        SectionTitle(l10n.notificationsAlerts),
        option(
          Icons.alarm,
          l10n.reminders,
          prefs.reminders,
          (on) => set(prefs.copyWith(reminders: on)),
          l10n.remindersHint,
        ),
        option(
          Icons.visibility_outlined,
          l10n.notifyPreview,
          prefs.notifyPreview,
          (on) => set(prefs.copyWith(notifyPreview: on)),
          l10n.notifyPreviewHint,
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
