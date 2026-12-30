// Under the contacts: people of the phone book who are on GudVib too.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/avatars.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../settings/presentation/section_screens.dart';
import '../data/device_people.dart';
import '../data/finders_repository.dart';
import 'connect_button.dart';

/// The phone book is sent again once each time the application runs, so that
/// new numbers count.
final _refreshedProvider = Provider<Set<bool>>((ref) => {});

final suggestionsProvider = FutureProvider.autoDispose<Suggestions>((
  ref,
) async {
  final finders = ref.watch(findersProvider);
  final found = await finders.suggestions();
  final phone = ref.read(devicePeopleProvider);
  if (!found.enabled || phone == null) return found;
  if (!ref.read(_refreshedProvider).add(true)) return found;
  // Never asks: a permission taken back leaves what was there.
  final numbers = await phone.phonebook(ask: false);
  if (numbers == null) return found;
  try {
    await finders.savePhonebook(numbers);
    return await finders.suggestions();
  } on AuthFailure {
    return found;
  }
}, retry: (_, _) => null);

class SuggestionsSection extends ConsumerStatefulWidget {
  const SuggestionsSection({super.key});

  @override
  ConsumerState<SuggestionsSection> createState() => _SuggestionsSectionState();
}

class _SuggestionsSectionState extends ConsumerState<SuggestionsSection> {
  var _busy = false;

  Future<void> _run(Future<void> Function() change) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await change();
      ref.invalidate(suggestionsProvider);
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _allow(DevicePeople phone) => _run(() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final numbers = await phone.phonebook();
    if (numbers == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.phonebookRefused)));
      return;
    }
    await ref.read(findersProvider).savePhonebook(numbers);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final found = ref.watch(suggestionsProvider).value;
    final phone = ref.watch(devicePeopleProvider);
    if (found == null || !found.enabled && phone == null) {
      return const SizedBox.shrink();
    }
    if (!found.enabled) {
      return Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: theme.colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Spacing.s,
              children: [
                Text(
                  l10n.phonebookTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(l10n.phonebookWhy),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton(
                    onPressed: _busy ? null : () => _allow(phone!),
                    child: Text(l10n.phonebookAllow),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.m,
            Spacing.s,
            Spacing.s,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.suggestions,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              PopupMenuButton<bool>(
                tooltip: l10n.moreOptions,
                onSelected: (_) =>
                    _run(ref.read(findersProvider).forgetPhonebook),
                itemBuilder: (_) => [
                  PopupMenuItem(value: true, child: Text(l10n.phonebookStop)),
                ],
              ),
            ],
          ),
        ),
        if (!found.hasNumber)
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: Text(l10n.phonebookAddNumber),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute<void>(builder: (_) => const AccountSection()),
              );
              ref.invalidate(suggestionsProvider);
            },
          ),
        if (found.items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: Text(
              l10n.suggestionsNone,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
        for (final Contact person in found.items)
          ListTile(
            key: ValueKey(person.username),
            leading: PersonAvatar(person.username, person.displayName),
            title: Text(
              person.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '@${person.username}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: ConnectButton(person.username),
          ),
      ],
    );
  }
}
