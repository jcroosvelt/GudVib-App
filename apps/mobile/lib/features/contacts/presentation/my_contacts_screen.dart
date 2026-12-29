import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/avatars.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../broadcast/broadcast_screens.dart';
import '../../search/unified_search.dart';
import 'contact_tile.dart';
import 'invite_sheet.dart';

final requestsProvider = FutureProvider.autoDispose<List<Contact>>(
  (ref) => ref.watch(accountRepositoryProvider).requests(),
  retry: (_, _) => null,
);

final contactsProvider = FutureProvider.autoDispose<List<Contact>>(
  (ref) => ref.watch(accountRepositoryProvider).contacts(),
  retry: (_, _) => null,
);

/// Opened by the "new message" button: the people of GudVib this account keeps
/// or already talks with. The phone book of the device is never read.
class MyContactsScreen extends ConsumerStatefulWidget {
  const MyContactsScreen({this.forCall = false, super.key});

  /// Opened by "new call": choosing someone rings them at once.
  final bool forCall;

  @override
  ConsumerState<MyContactsScreen> createState() => _MyContactsScreenState();
}

class _MyContactsScreenState extends ConsumerState<MyContactsScreen> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final contacts = ref.watch(contactsProvider);
    final query = _query.toLowerCase().replaceFirst('@', '');
    final found = contacts.value ?? const <Contact>[];
    final requests = ref.watch(requestsProvider).value ?? const <Contact>[];

    Future<void> answer(Contact asking, bool accept) async {
      final messenger = ScaffoldMessenger.of(context);
      final repository = ref.read(accountRepositoryProvider);
      try {
        await (accept
            ? repository.addContact(asking.username)
            : repository.removeContact(asking.username));
      } on AuthFailure catch (error) {
        messenger.showSnackBar(
          SnackBar(content: Text(failureMessage(l10n, error.reason))),
        );
      }
      ref.invalidate(requestsProvider);
      ref.invalidate(contactsProvider);
    }

    Widget action(IconData icon, String label, VoidCallback onTap) => ListTile(
      minVerticalPadding: 8,
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        child: Icon(icon),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      onTap: onTap,
    );

    return BrandScaffold(
      leading: const BackButton(),
      title: Text(widget.forCall ? l10n.newCall : l10n.contactsTitle),
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(requestsProvider);
          return ref.refresh(contactsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: Spacing.m),
          children: [
            Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: TextField(
                inputFormatters: [LengthLimitingTextInputFormatter(100)],
                autocorrect: false,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: l10n.searchPeople,
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  filled: true,
                  border: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.circular(Spacing.l),
                  ),
                ),
              ),
            ),
            if (query.isNotEmpty)
              UnifiedSearch(query: _query, forCall: widget.forCall)
            else ...[
              if (!widget.forCall)
                action(
                  Icons.group_add,
                  l10n.newGroup,
                  () => context.push(Routes.newGroup),
                ),
              if (!widget.forCall)
                action(
                  Icons.campaign,
                  'Broadcast',
                  () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BroadcastsScreen(),
                    ),
                  ),
                ),
              action(Icons.share, l10n.invite, () => invite(context, ref)),
              if (requests.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.m,
                    Spacing.m,
                    Spacing.m,
                    Spacing.s,
                  ),
                  child: Text(
                    l10n.requestsTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              for (final asking in requests)
                ListTile(
                  leading: PersonAvatar(asking.username, asking.displayName),
                  title: Text(
                    asking.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('@${asking.username}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filled(
                        tooltip: l10n.requestAccept,
                        icon: const Icon(Icons.check),
                        onPressed: () => answer(asking, true),
                      ),
                      IconButton(
                        tooltip: l10n.requestRefuse,
                        icon: const Icon(Icons.close),
                        onPressed: () => answer(asking, false),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.m,
                  Spacing.m,
                  Spacing.m,
                  Spacing.s,
                ),
                child: Text(
                  l10n.contactsOnGudVib,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (contacts.isLoading && !contacts.hasValue)
                const Center(child: CircularProgressIndicator())
              else if (contacts.hasError)
                Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Column(
                    children: [
                      Text(l10n.serverError, textAlign: TextAlign.center),
                      TextButton(
                        onPressed: () => ref.invalidate(contactsProvider),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                )
              else if (found.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Text(l10n.contactsEmpty, textAlign: TextAlign.center),
                ),
              for (final contact in found)
                ContactTile(contact, forCall: widget.forCall),
            ],
          ],
        ),
      ),
    );
  }
}
