import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import 'account_repository.dart';
import 'failure_message.dart';

/// Tells GudVib about an account. No message is attached: they are unreadable
/// to the server, and sharing one is the reporter's own choice.
Future<void> reportPerson(
  BuildContext context,
  WidgetRef ref,
  String username,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final repository = ref.read(accountRepositoryProvider);
  final reasons = {
    'spam': l10n.reportSpam,
    'harassment': l10n.reportHarassment,
    'impersonation': l10n.reportImpersonation,
    'illegal_content': l10n.reportIllegal,
    'other': l10n.reportOther,
  };
  var reason = 'spam';
  var details = '';
  final send = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(l10n.reportTitle(username)),
        scrollable: true,
        content: Column(
          children: [
            RadioGroup<String>(
              groupValue: reason,
              onChanged: (value) => setState(() => reason = value!),
              child: Column(
                children: [
                  for (final entry in reasons.entries)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: entry.key,
                      title: Text(entry.value),
                    ),
                ],
              ),
            ),
            TextField(
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(1000)],
              maxLines: 3,
              onChanged: (value) => details = value,
              decoration: InputDecoration(labelText: l10n.reportDetails),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.reportSend),
          ),
        ],
      ),
    ),
  );
  if (send != true) return;
  try {
    await repository.report(username, reason, details);
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
  } on AuthFailure catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(failureMessage(l10n, error.reason))),
    );
  }
}
