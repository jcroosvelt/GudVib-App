import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/info_parts.dart';
import '../../../core/widgets/photo_view.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/secure_screen.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/person_facts.dart';
import '../../account/avatars.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../browser/link_text.dart';
import '../../presence/presence.dart';
import '../chats_controller.dart';
import '../data/chat_models.dart';
import 'chat_info_actions.dart';
import 'chat_options.dart';

/// What someone lets others see of them. Null offline or when hidden.
/// The profile of the other person of a conversation.
class ContactInfoScreen extends ConsumerWidget {
  const ContactInfoScreen({required this.chatId, super.key});

  final String chatId;

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    Conversation chat,
  ) async {
    final chats = ref.read(chatsProvider.notifier);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(chat.alias, chat.realName),
    );
    if (name != null) await chats.rename(chat.id, name);
  }

  Future<void> _block(
    BuildContext context,
    WidgetRef ref,
    Conversation chat,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(accountRepositoryProvider);
    if (!await confirm(
      context,
      l10n.block,
      l10n.blockQuestion(chat.username),
      l10n.block,
    )) {
      return;
    }
    try {
      await repository.block(chat.username);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.blockedDone(chat.username))),
      );
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final chat = ref.watch(chatsProvider).byId(chatId);
    if (chat == null) {
      return BrandScaffold(
        title: Text(l10n.profile),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final person = ref.watch(personProvider(chat.username)).value;
    final photo = ref.watch(avatarProvider(chat.username)).value;
    final presence = ref.watch(presenceProvider)[chat.username];
    final seen = presenceText(context, presence, DateTime.now());
    final bio = person?.bio ?? '';
    return SecureScreen(
      block: !(person?.captureAllowed ?? true),
      child: BrandScaffold(
        title: Text(l10n.profile),
        body: ListView(
          padding: const EdgeInsets.only(bottom: Spacing.l),
          children: [
            const SizedBox(height: Spacing.l),
            Center(
              child: Semantics(
                button: photo != null,
                label: l10n.viewPhoto,
                child: GestureDetector(
                  onTap: photo == null ? null : () => viewPhoto(context, photo),
                  child: Avatar(
                    chat.displayName,
                    radius: 56,
                    photo: false,
                    online: presence?.online ?? false,
                    image: photo,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // As wide as the button, so that the name stays centred.
                const SizedBox(width: 48),
                Flexible(
                  child: PremiumName(
                    chat.displayName,
                    username: chat.username,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.renameContact,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: scheme.primary,
                  ),
                  onPressed: () => _rename(context, ref, chat),
                ),
              ],
            ),
            Text(
              ['@${chat.username}', ?seen].join(' · '),
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: Spacing.m),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
              child: Row(children: chatShortcuts(context, ref, chat)),
            ),
            PersonFacts(chat.username),
            if (bio.isNotEmpty)
              InfoCard(
                title: l10n.channelAbout,
                children: [ListTile(title: LinkText(bio))],
              ),
            InfoCard(children: chatRows(context, ref, chat)),
            InfoCard(
              children: [
                ListTile(
                  iconColor: scheme.error,
                  textColor: scheme.error,
                  leading: const Icon(Icons.block),
                  title: Text(
                    l10n.block,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onTap: () => _block(context, ref, chat),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Their own name is shown in the empty field: leaving it empty gives it back.
class _NameDialog extends StatefulWidget {
  const _NameDialog(this.alias, this.realName);

  final String alias;
  final String realName;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.alias);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.renameContact),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 60,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (value) => Navigator.pop(context, value),
        decoration: InputDecoration(
          hintText: widget.realName,
          helperText: l10n.renameContactNote,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _name.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
