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
import '../../account/report_dialog.dart';
import '../../auth/data/auth_repository.dart';
import '../../broadcast/broadcast_screens.dart';
import '../../calls/presentation/call_screen.dart';
import '../../chats/chats_controller.dart';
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

  var _starting = false;

  Future<void> _choose(Contact contact, {bool video = false}) async {
    if (_starting) return;
    _starting = true;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final id = await ref.read(chatsProvider.notifier).open(contact.username);
      if (!widget.forCall) {
        router.pushReplacement(Routes.chat(id));
        return;
      }
      if (!mounted) return;
      await startCall(context, id, video: video);
      // Back to the calls, not to the list, once the call is over.
      if (router.canPop()) router.pop();
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    } on Exception {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.encryptionUnavailable)),
      );
    } finally {
      _starting = false;
    }
  }

  Future<void> _actions(Contact contact) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, icon, label) in [
              contact.saved
                  ? ('remove', Icons.person_remove, l10n.removeContact)
                  : ('add', Icons.person_add, l10n.saveContact),
              ('block', Icons.block, l10n.block),
              ('report', Icons.flag_outlined, l10n.report),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.pop(sheet, value),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'report') {
      await reportPerson(context, ref, contact.username);
      return;
    }
    final repository = ref.read(accountRepositoryProvider);
    try {
      switch (choice) {
        case 'add':
          await repository.addContact(contact.username);
        case 'remove':
          await repository.removeContact(contact.username);
        case 'block':
          await repository.block(contact.username);
          messenger.showSnackBar(
            SnackBar(content: Text(l10n.blockedDone(contact.username))),
          );
      }
      ref.invalidate(contactsProvider);
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final contacts = ref.watch(contactsProvider);
    final query = _query.toLowerCase().replaceFirst('@', '');
    final found = [
      for (final c in contacts.value ?? const <Contact>[])
        if (c.displayName.toLowerCase().contains(query) ||
            c.username.contains(query))
          c,
    ];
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

    Future<void> add() async {
      await context.push(Routes.people);
      ref.invalidate(contactsProvider);
    }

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
            action(Icons.person_add, l10n.addContact, add),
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
                child: Text(
                  query.isEmpty ? l10n.contactsEmpty : l10n.nobodyFound,
                  textAlign: TextAlign.center,
                ),
              ),
            for (final contact in found)
              ListTile(
                leading: PersonAvatar(contact.username, contact.displayName),
                title: Text(
                  contact.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('@${contact.username}'),
                trailing: widget.forCall
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final video in [false, true])
                            IconButton(
                              tooltip: video ? l10n.videoCall : l10n.audioCall,
                              color: scheme.primary,
                              icon: Icon(video ? Icons.videocam : Icons.call),
                              onPressed: () => _choose(contact, video: video),
                            ),
                        ],
                      )
                    : IconButton(
                        tooltip: l10n.moreOptions,
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => _actions(contact),
                      ),
                onTap: () => _choose(contact),
              ),
          ],
        ),
      ),
    );
  }
}
