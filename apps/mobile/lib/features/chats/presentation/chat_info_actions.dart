// What the info page of a contact and that of a group both offer.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/info_parts.dart';
import '../../../l10n/app_localizations.dart';
import '../../lock/app_lock.dart';
import '../../lock/lock_screen.dart';
import '../chats_controller.dart';
import '../data/chat_models.dart';
import 'shared_media_screen.dart';

/// Pin, favourite and lock, as round buttons under the name.
List<Widget> chatShortcuts(
  BuildContext context,
  WidgetRef ref,
  Conversation chat,
) {
  final l10n = AppLocalizations.of(context);
  final chats = ref.read(chatsProvider.notifier);
  return [
    QuickAction(
      icon: chat.pinned ? Icons.push_pin : Icons.push_pin_outlined,
      label: chat.pinned ? l10n.quickUnpin : l10n.quickPin,
      onTap: () => chats.edit(chat.id, (c) => c.pinned = !chat.pinned),
    ),
    QuickAction(
      icon: chat.favorite ? Icons.star : Icons.star_outline,
      label: l10n.quickFavorite,
      selected: chat.favorite,
      onTap: () => chats.edit(chat.id, (c) => c.favorite = !chat.favorite),
    ),
    QuickAction(
      icon: chat.locked ? Icons.lock : Icons.lock_open,
      label: chat.locked ? l10n.quickUnlock : l10n.quickLock,
      onTap: () async {
        if (chat.locked) {
          // Unlocking needs the code, as from the list.
          if (!await askPin(context, ref)) return;
        } else if (!ref.read(lockProvider).hasPin) {
          if (!await choosePin(context, ref)) return;
        }
        await chats.edit(chat.id, (c) => c.locked = !chat.locked);
      },
    ),
  ];
}

/// Shared media and the safety number of an encrypted conversation.
List<Widget> chatRows(BuildContext context, WidgetRef ref, Conversation chat) {
  final l10n = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  return [
    ListTile(
      leading: Icon(Icons.perm_media_outlined, color: scheme.primary),
      title: Text(l10n.sharedMedia),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => SharedMediaScreen(chat.id)),
      ),
    ),
    ListTile(
      leading: Icon(Icons.verified_user_outlined, color: scheme.primary),
      title: Text(l10n.safetyNumber),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _showSafetyNumber(context, ref, chat.id),
    ),
  ];
}

/// The number two people compare to check that nobody stands between them.
Future<void> _showSafetyNumber(
  BuildContext context,
  WidgetRef ref,
  String chatId,
) async {
  final l10n = AppLocalizations.of(context);
  final number = await ref.read(chatsProvider).messaging?.safetyNumber(chatId);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.safetyNumber),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (number != null) ...[
            SelectableText(
              [
                for (var i = 0; i < number.length; i += 5)
                  number.substring(i, i + 5),
              ].join('  '),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, height: 1.8),
            ),
            const SizedBox(height: Spacing.m),
          ],
          Text(number == null ? l10n.safetyNumberLater : l10n.safetyNumberHelp),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    ),
  );
}
