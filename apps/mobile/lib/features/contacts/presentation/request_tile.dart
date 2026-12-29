import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/avatars.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import '../requests.dart';
import 'my_contacts_screen.dart' show contactsProvider;

/// Someone asks to connect: accept and write, or refuse.
class RequestTile extends ConsumerStatefulWidget {
  const RequestTile(this.asking, {super.key});

  final Contact asking;

  @override
  ConsumerState<RequestTile> createState() => _RequestTileState();
}

class _RequestTileState extends ConsumerState<RequestTile> {
  var _busy = false;

  Future<void> _answer(bool accept) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final repository = ref.read(accountRepositoryProvider);
    final chats = ref.read(chatsProvider.notifier);
    final ready = ref.read(chatsProvider).messaging != null;
    final username = widget.asking.username;
    final container = ProviderScope.containerOf(context);
    setState(() => _busy = true);
    try {
      await (accept
          ? repository.addContact(username)
          : repository.removeContact(username));
      // The row leaves the list, and this widget with it.
      container
        ..invalidate(requestsProvider)
        ..invalidate(contactsProvider);
      if (accept && ready) {
        router.push(Routes.chat(await chats.open(username)));
      }
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    } on Exception {
      // Accepted, but the conversation could not be opened yet.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final asking = widget.asking;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.m),
      minVerticalPadding: 10,
      horizontalTitleGap: 12,
      leading: PersonAvatar(asking.username, asking.displayName),
      title: Text(
        asking.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.requestReceived('@${asking.username}')),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _busy ? null : () => _answer(true),
                child: Text(l10n.requestAccept),
              ),
              OutlinedButton(
                onPressed: _busy ? null : () => _answer(false),
                child: Text(l10n.requestRefuse),
              ),
            ],
          ),
        ],
      ),
      trailing: Badge(
        largeSize: 20,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        label: const Text('1'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        textColor: Theme.of(context).colorScheme.onPrimary,
      ),
    );
  }
}
