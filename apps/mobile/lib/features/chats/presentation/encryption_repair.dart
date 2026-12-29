import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../auth/auth_controller.dart';
import '../chats_controller.dart';

String encryptionProblemText(
  AppLocalizations l10n,
  EncryptionProblem? problem,
) => switch (problem) {
  EncryptionProblem.engine => l10n.encryptionNoEngine,
  EncryptionProblem.keysLost => l10n.encryptionKeysLost,
  EncryptionProblem.other => l10n.encryptionFailed,
  null => l10n.encryptionUnavailable,
};

/// The way out of a device that cannot encrypt.
class EncryptionRepair extends ConsumerWidget {
  const EncryptionRepair({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lost = ref.watch(
      chatsProvider.select((s) => s.problem == EncryptionProblem.keysLost),
    );
    return Padding(
      // Clear of the button that floats in the corner.
      padding: const EdgeInsets.only(bottom: 88),
      child: FilledButton.icon(
        onPressed: () => lost
            ? ref.read(authProvider.notifier).resetDevice()
            : ref.read(chatsProvider.notifier).restart(),
        icon: Icon(lost ? Icons.build : Icons.refresh),
        label: Text(lost ? l10n.repair : l10n.retry),
      ),
    );
  }
}
