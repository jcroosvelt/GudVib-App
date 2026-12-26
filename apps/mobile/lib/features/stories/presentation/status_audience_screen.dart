import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../chats/chats_controller.dart';
import '../../settings/preferences.dart';
import '../../settings/presentation/settings_widgets.dart';

/// Who gets my statuses, and whose I set aside.
class StatusAudienceScreen extends ConsumerWidget {
  const StatusAudienceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    final state = ref.watch(chatsProvider);
    void set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    final contacts = [
      for (final chat in state.conversations)
        if (chat.isContact) chat,
    ];
    final choosing =
        prefs.statusAudience == StatusAudience.except ||
        prefs.statusAudience == StatusAudience.only;
    final muted = [
      for (final chat in state.conversations)
        if (prefs.statusMuted.contains(chat.isGroup ? chat.id : chat.peerId))
          chat,
    ];
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.statusPrivacy),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          SectionTitle(l10n.privacyStories),
          RadioGroup<StatusAudience>(
            groupValue: prefs.statusAudience,
            // Another kind of list starts over.
            onChanged: (value) => set(
              prefs.copyWith(statusAudience: value, statusPeople: const []),
            ),
            child: Column(
              children: [
                for (final (value, label) in [
                  (StatusAudience.contacts, l10n.myContacts),
                  (StatusAudience.except, l10n.contactsExcept),
                  (StatusAudience.only, l10n.onlyThese),
                  (StatusAudience.nobody, l10n.audienceNobody),
                ])
                  RadioListTile(value: value, title: Text(label)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Text(
              l10n.statusAudienceHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (choosing) ...[
            SectionTitle(l10n.yourContacts),
            if (contacts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Text(l10n.noContactsYet),
              ),
            for (final chat in contacts)
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 26),
                secondary: Avatar(chat.displayName, photo: false),
                title: Text(chat.displayName),
                value: prefs.statusPeople.contains(chat.id),
                onChanged: (on) => set(
                  prefs.copyWith(
                    statusPeople: [
                      ...prefs.statusPeople.where((id) => id != chat.id),
                      if (on ?? false) chat.id,
                    ],
                  ),
                ),
              ),
          ],
          SectionTitle(l10n.mutedStatuses),
          if (muted.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Text(l10n.noMuted),
            ),
          for (final chat in muted)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 26),
              leading: Avatar(
                chat.displayName,
                photo: false,
                group: chat.isGroup,
                image: chat.photoBytes,
              ),
              title: Text(chat.displayName),
              trailing: TextButton(
                onPressed: () => set(
                  prefs.copyWith(
                    statusMuted: [
                      ...prefs.statusMuted.where(
                        (k) => k != (chat.isGroup ? chat.id : chat.peerId),
                      ),
                    ],
                  ),
                ),
                child: Text(l10n.unmuteStatuses),
              ),
            ),
        ],
      ),
    );
  }
}
