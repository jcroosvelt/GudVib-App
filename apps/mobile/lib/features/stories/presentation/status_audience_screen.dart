import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/avatars.dart';
import '../../chats/chats_controller.dart';
import '../../contacts/presentation/my_contacts_screen.dart'
    show contactsProvider;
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
    Future<void> choose(StatusAudience value) async {
      if (value != StatusAudience.except && value != StatusAudience.only) {
        set(prefs.copyWith(statusAudience: value, statusPeople: const []));
        return;
      }
      // Another kind of list starts over.
      final picked = await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<List<String>>(
          builder: (_) => _PeoplePicker(
            title: value == StatusAudience.except
                ? l10n.contactsExcept
                : l10n.onlyThese,
            chosen: prefs.statusAudience == value
                ? prefs.statusPeople
                : const [],
          ),
        ),
      );
      if (picked == null) return;
      set(prefs.copyWith(statusAudience: value, statusPeople: picked));
    }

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
          for (final (value, label) in [
            (StatusAudience.contacts, l10n.myContacts),
            (StatusAudience.except, l10n.contactsExcept),
            (StatusAudience.only, l10n.onlyThese),
            (StatusAudience.nobody, l10n.audienceNobody),
          ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 26),
              leading: Icon(
                prefs.statusAudience == value
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              selected: prefs.statusAudience == value,
              title: Text(label),
              subtitle:
                  prefs.statusAudience == value &&
                      (value == StatusAudience.except ||
                          value == StatusAudience.only)
                  ? Text(l10n.peopleChosen(prefs.statusPeople.length))
                  : null,
              // Touched again, the list opens again.
              onTap: () => choose(value),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Text(
              l10n.statusAudienceHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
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

/// My contacts, to tick those a list is about.
class _PeoplePicker extends ConsumerStatefulWidget {
  const _PeoplePicker({required this.title, required this.chosen});

  final String title;
  final List<String> chosen;

  @override
  ConsumerState<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends ConsumerState<_PeoplePicker> {
  late final _chosen = widget.chosen.toSet();
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final direct = {
      for (final chat in ref.watch(chatsProvider).conversations)
        if (!chat.isGroup) chat.username: chat,
    };
    // Those I write to, and the contacts not written to yet.
    final people = {
      for (final chat in direct.values)
        if (chat.isContact) chat.username: chat.displayName,
      for (final c in ref.watch(contactsProvider).value ?? const <Contact>[])
        c.username: c.displayName,
    };
    List<String> keys(String username) => [?direct[username]?.id, username];
    bool ticked(String username) => keys(username).any(_chosen.contains);
    final typed = _query.trim().toLowerCase();
    final shown = [
      for (final MapEntry(key: username, value: name) in people.entries)
        if (name.toLowerCase().contains(typed) || username.contains(typed))
          (username, name),
    ]..sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(widget.title),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: TextField(
              autocorrect: false,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                labelText: l10n.search,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                if (people.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(Spacing.l),
                    child: Text(
                      l10n.noContactsToChoose,
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final (username, name) in shown)
                  CheckboxListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 26),
                    secondary: PersonAvatar(username, name),
                    title: Text(name),
                    subtitle: Text('@$username'),
                    value: ticked(username),
                    onChanged: (on) => setState(() {
                      _chosen.removeAll(keys(username));
                      // The conversation stays theirs if the pseudo changes.
                      if (on ?? false) _chosen.add(keys(username).first);
                    }),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Navigator.pop(context, _chosen.toList()),
                child: Text(l10n.save),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
