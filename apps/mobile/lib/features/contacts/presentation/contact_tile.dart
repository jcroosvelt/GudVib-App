import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/avatars.dart';
import '../../account/failure_message.dart';
import '../../account/report_dialog.dart';
import '../../auth/data/auth_repository.dart';
import '../../calls/presentation/call_screen.dart';
import '../../chats/chats_controller.dart';
import 'my_contacts_screen.dart' show contactsProvider;

/// A contact, the same in the list and in the search: a touch writes (or
/// calls), the other actions are beside.
class ContactTile extends ConsumerStatefulWidget {
  const ContactTile(
    this.contact, {
    this.forCall = false,
    this.onChanged,
    super.key,
  });

  final Contact contact;

  /// In the list opened by "new call": choosing someone rings them at once.
  final bool forCall;

  /// Called once the person was removed or blocked.
  final VoidCallback? onChanged;

  @override
  ConsumerState<ContactTile> createState() => _ContactTileState();
}

class _ContactTileState extends ConsumerState<ContactTile> {
  var _starting = false;

  Future<void> _choose(Contact contact, {bool video = false}) async {
    if (_starting) return;
    _starting = true;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      // No encryption on this device, or none yet: nothing can be opened.
      if (ref.read(chatsProvider).messaging == null) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.encryptionUnavailable)),
        );
        return;
      }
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
      widget.onChanged?.call();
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
    final contact = widget.contact;
    return ListTile(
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
    );
  }
}
