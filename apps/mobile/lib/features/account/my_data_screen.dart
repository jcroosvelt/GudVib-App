import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../media/data/media_platform.dart';
import 'account_repository.dart';
import 'failure_message.dart';

/// What the server keeps, a copy of it, and the deletion of the account.
class MyDataScreen extends ConsumerStatefulWidget {
  const MyDataScreen({super.key});

  @override
  ConsumerState<MyDataScreen> createState() => _MyDataScreenState();
}

class _MyDataScreenState extends ConsumerState<MyDataScreen> {
  var _busy = false;

  Future<void> _download() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final data = await ref.read(accountRepositoryProvider).exportData();
      final saved = await saveFileToDevice(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
        'gudvib-mes-donnees.json',
        'application/json',
      );
      if (saved) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.myDataSaved)));
      }
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final auth = ref.read(authProvider);
    final username = auth is SignedIn ? auth.account.username : '';
    final deleted = await showDialog<bool>(
      context: context,
      builder: (context) => _DeleteDialog(username: username),
    );
    if (deleted == true) {
      await ref.read(authProvider.notifier).accountDeleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kept = [
      (Icons.person_outline, l10n.myDataAccount),
      (Icons.devices, l10n.myDataDevices),
      (Icons.schedule, l10n.myDataDurations),
      (Icons.lock_outline, l10n.myDataSealed),
    ];
    return BrandScaffold(
      title: Text(l10n.myData),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.m),
        children: [
          Text(
            l10n.myDataKept,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          for (final (icon, text) in kept)
            ListTile(leading: Icon(icon), title: Text(text)),
          const SizedBox(height: Spacing.m),
          FilledButton.icon(
            onPressed: _busy ? null : _download,
            icon: const Icon(Icons.download),
            label: Text(l10n.myDataDownload),
          ),
          const SizedBox(height: Spacing.l),
          const Divider(),
          Text(l10n.deleteAccountWarning),
          const SizedBox(height: Spacing.m),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: _busy ? null : _delete,
            icon: const Icon(Icons.delete_forever),
            label: Text(l10n.deleteAccount),
          ),
        ],
      ),
    );
  }
}

class _DeleteDialog extends ConsumerStatefulWidget {
  const _DeleteDialog({required this.username});

  final String username;

  @override
  ConsumerState<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends ConsumerState<_DeleteDialog> {
  final _name = TextEditingController();
  final _pin = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _pin.dispose();
    super.dispose();
  }

  bool get _matches => normalizeUsername(_name.text) == widget.username;

  Future<void> _confirm() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(accountRepositoryProvider)
          .deleteAccount(
            username: widget.username,
            pin: _pin.text.isEmpty ? null : _pin.text,
          );
      if (mounted) Navigator.pop(context, true);
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (error.reason) {
          AuthFailureReason.pinRequired ||
          AuthFailureReason.pinWrong => l10n.pinWrong,
          AuthFailureReason.pinLocked => l10n.pinWait,
          _ => failureMessage(l10n, error.reason),
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.deleteAccount),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.deleteAccountType(widget.username)),
          TextField(
            controller: _name,
            autofocus: true,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(prefixText: '@', errorText: _error),
          ),
          TextField(
            controller: _pin,
            obscureText: true,
            maxLength: 4,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l10n.deleteAccountPin),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: _busy || !_matches ? null : _confirm,
          child: Text(l10n.deleteForGood),
        ),
      ],
    );
  }
}
