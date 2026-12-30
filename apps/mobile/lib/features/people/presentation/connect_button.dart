// Sends a connection request from a list, and says it was sent.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';

class ConnectButton extends ConsumerStatefulWidget {
  const ConnectButton(this.username, {this.link = 'none', super.key});

  final String username;

  /// `none`, `sent` or `received`.
  final String link;

  @override
  ConsumerState<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends ConsumerState<ConnectButton> {
  var _busy = false;
  var _done = false;

  Future<void> _connect() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      // Accepts the request when the other side already asked.
      await ref.read(accountRepositoryProvider).addContact(widget.username);
      if (mounted) setState(() => _done = true);
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sent = widget.link == 'sent' || _done && widget.link == 'none';
    final accepted = _done && widget.link == 'received';
    if (accepted) return const Icon(Icons.check_circle);
    return FilledButton.tonal(
      onPressed: sent || _busy ? null : _connect,
      child: Text(
        sent
            ? l10n.liveAsked
            : widget.link == 'received'
            ? l10n.requestAccept
            : l10n.connect,
      ),
    );
  }
}
