import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/account_slots.dart';

/// The accounts signed in on this device: one touch changes, another adds.
Future<void> showAccounts(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final auth = ref.read(authProvider);
  final mine = auth is SignedIn ? auth.account.username : '';
  final controller = ref.read(authProvider.notifier);
  final accounts = await controller.accounts();
  if (!context.mounted) return;
  final choice = await showModalBottomSheet<int>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final account in accounts)
            ListTile(
              leading: PersonAvatar(account.username, account.name, radius: 22),
              title: Text(account.name),
              subtitle: Text('@${account.username}'),
              trailing: account.username == mine
                  ? const Icon(Icons.check_circle, color: Color(0xFF12B5D6))
                  : null,
              onTap: () => Navigator.pop(
                sheet,
                account.username == mine ? null : account.slot,
              ),
            ),
          if (accounts.length < maxAccounts)
            ListTile(
              leading: const CircleAvatar(radius: 22, child: Icon(Icons.add)),
              title: Text(l10n.addAccount),
              onTap: () => Navigator.pop(sheet, -1),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Text(
              l10n.accountsHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    ),
  );
  if (choice == null) return;
  if (choice < 0) {
    await controller.addAccount();
  } else {
    await controller.switchTo(choice);
  }
}
