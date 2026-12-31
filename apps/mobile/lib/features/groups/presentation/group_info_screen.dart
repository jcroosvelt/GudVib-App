import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/ask_text.dart';
import '../../../core/widgets/info_parts.dart';
import '../../../core/widgets/photo_view.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../stories/presentation/status_actions.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../browser/link_text.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/chat_models.dart';
import '../../chats/data/messaging.dart';
import '../../chats/presentation/chat_info_actions.dart';
import '../../chats/presentation/chat_options.dart';
import '../../wallet/wallet.dart';
import '../../wallet/wallet_screens.dart';
import 'group_photo.dart';
import 'group_photo_button.dart';
import 'person_search.dart';
import '../../account/avatars.dart';

/// Members of a group, and what this account may do with them.
class GroupInfoScreen extends ConsumerStatefulWidget {
  const GroupInfoScreen({required this.chatId, super.key});

  final String chatId;

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  var _busy = false;

  ChatsController get _chats => ref.read(chatsProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Others may have changed it meanwhile.
    Future.microtask(() async {
      try {
        await _chats.refreshGroup(widget.chatId);
      } on AuthFailure {
        // Shows what this device knows.
      }
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.messageNotSent)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rename(Conversation chat) async {
    final l10n = AppLocalizations.of(context);
    final name = await askText(
      context,
      title: l10n.groupName,
      initial: chat.name,
      maxLength: 60,
    );
    if (name == null || name.isEmpty || name == chat.name) return;
    await _run(() => _chats.editGroup(chat.id, name: name));
  }

  Future<void> _describe(Conversation chat) async {
    final l10n = AppLocalizations.of(context);
    final text = await askText(
      context,
      title: l10n.channelAbout,
      initial: chat.description,
      maxLength: maxGroupDescription,
      maxLines: 6,
    );
    if (text == null || text == chat.description) return;
    await _run(() => _chats.editGroup(chat.id, description: text));
  }

  Future<void> _changePhoto(Conversation chat) async {
    final photo = await changeGroupPhoto(
      context,
      ref,
      current: chat.photoBytes,
    );
    if (photo == null || !mounted) return;
    await _run(() => _chats.editGroup(chat.id, photo: photo));
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final chat = ref.read(chatsProvider).byId(widget.chatId);
    if (chat == null) return;
    final present = {for (final m in chat.members.values) m.username};
    final username = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        // Above the keyboard.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: Column(
            children: [
              Text(
                l10n.addMember,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: PersonSearch(
                    exclude: present,
                    onTap: (person) => Navigator.pop(context, person.username),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (username == null) return;
    await _run(() => _chats.addMember(widget.chatId, username));
  }

  /// What may be done with one member.
  Future<void> _manage(GroupMember member, {required bool owner}) async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonAvatar(member.username, member.displayName, radius: 34),
            const SizedBox(height: Spacing.s),
            Text(
              member.displayName,
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
            Text('@${member.username}'),
            const SizedBox(height: Spacing.s),
            if (owner)
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: Text(member.admin ? l10n.removeAdmin : l10n.makeAdmin),
                onTap: () =>
                    Navigator.pop(sheet, member.admin ? 'member' : 'admin'),
              ),
            ListTile(
              iconColor: Theme.of(sheet).colorScheme.error,
              textColor: Theme.of(sheet).colorScheme.error,
              leading: const Icon(Icons.person_remove_outlined),
              title: Text(l10n.removeMember),
              onTap: () => Navigator.pop(sheet, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action != 'remove') {
      await _run(() => _chats.setRole(widget.chatId, member.username, action));
    } else if (await confirm(
      context,
      l10n.removeMember,
      l10n.removeMemberQuestion(member.displayName),
      l10n.removeMember,
    )) {
      await _run(() => _chats.removeMember(widget.chatId, member.username));
    }
  }

  Future<void> _leave() async {
    final l10n = AppLocalizations.of(context);
    final router = GoRouter.of(context);
    if (!await confirm(
      context,
      l10n.leaveGroup,
      l10n.leaveGroupQuestion,
      l10n.leaveGroup,
    )) {
      return;
    }
    await _run(() async {
      await _chats.leaveGroup(widget.chatId);
      router.go(Routes.groups);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(chatsProvider);
    final chat = state.byId(widget.chatId);
    if (chat == null) {
      return BrandScaffold(
        title: Text(l10n.groupInfo),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final myId = state.messaging?.userId;
    final mine = chat.members[myId];
    final admin = !chat.left && (mine?.admin ?? false);
    final mayAdd = !chat.left && chat.mayAdd(myId);
    final mayEdit = !chat.left && chat.mayEdit(myId);
    final owner = mine?.role == 'owner';
    return BrandScaffold(
      title: Text(l10n.groupInfo),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          if (_busy) const LinearProgressIndicator(),
          const SizedBox(height: Spacing.l),
          GroupPhotoButton(
            name: chat.displayName,
            image: chat.photoBytes,
            label: l10n.groupPhoto,
            onTap: mayEdit && !_busy ? () => _changePhoto(chat) : null,
            onView: () => viewPhoto(context, chat.photoBytes!),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Balances the pencil, so that the name stays centred.
              if (mayEdit) const SizedBox(width: 48),
              Flexible(
                child: Text(
                  chat.displayName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (mayEdit)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: l10n.renameGroup,
                  onPressed: _busy ? null : () => _rename(chat),
                ),
            ],
          ),
          Text(
            l10n.memberCount(chat.members.length),
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: Spacing.m),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            child: Row(
              children: [
                if (mayAdd)
                  QuickAction(
                    icon: Icons.person_add_alt_1,
                    label: l10n.quickAdd,
                    onTap: _busy ? null : _add,
                  ),
                if (!chat.left && chat.maySend(myId))
                  QuickAction(
                    icon: Icons.add_circle_outline,
                    label: l10n.quickStatus,
                    onTap: () => addStatus(context, ref, group: chat),
                  ),
                ...chatShortcuts(context, ref, chat),
              ],
            ),
          ),
          InfoCard(
            children: [
              if (chat.description.isNotEmpty || mayEdit)
                ListTile(
                  title: chat.description.isEmpty
                      ? Text(
                          l10n.groupDescriptionAdd,
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : LinkText(chat.description),
                  trailing: mayEdit
                      ? const Icon(Icons.edit_outlined, size: 20)
                      : null,
                  onTap: mayEdit && !_busy ? () => _describe(chat) : null,
                ),
              ListTile(
                leading: Icon(Icons.verified_user, color: scheme.primary),
                title: Text(
                  l10n.groupEncrypted,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              if (!chat.left && ref.watch(walletRepositoryProvider) != null)
                ListTile(
                  leading: Icon(
                    Icons.account_balance_wallet_outlined,
                    color: scheme.primary,
                  ),
                  title: Text(
                    l10n.walletsTitle,
                    style: const TextStyle(fontSize: 14),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => WalletsScreen.open(context, chat.id),
                ),
              ...chatRows(context, ref, chat),
            ],
          ),
          if (admin)
            InfoCard(
              title: l10n.membersCan,
              children: [
                for (final (label, value, apply) in [
                  (
                    l10n.settingSend,
                    chat.membersCanSend,
                    (bool on) => (on, chat.membersCanAdd),
                  ),
                  (
                    l10n.settingAdd,
                    chat.membersCanAdd,
                    (bool on) => (chat.membersCanSend, on),
                  ),
                ])
                  SwitchListTile(
                    title: Text(label),
                    value: value,
                    onChanged: _busy
                        ? null
                        : (on) {
                            final (send, add) = apply(on);
                            _run(
                              () => _chats.setGroupSettings(
                                chat.id,
                                membersCanSend: send,
                                membersCanAdd: add,
                              ),
                            );
                          },
                  ),
              ],
            ),
          if (owner && !chat.left)
            InfoCard(
              children: [
                SwitchListTile(
                  title: Text(l10n.anonymousOwner),
                  subtitle: Text(l10n.anonymousOwnerHint),
                  value: chat.ownerAnonymous,
                  onChanged: _busy
                      ? null
                      : (on) =>
                            _run(() => _chats.setAnonymous(widget.chatId, on)),
                ),
              ],
            ),
          InfoCard(
            title: l10n.members,
            children: [
              for (final MapEntry(:key, value: member) in chat.members.entries)
                _memberRow(l10n, scheme, key == myId, member, admin, owner),
              for (final username in chat.invited)
                ListTile(
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: scheme.surfaceContainerHighest,
                    child: const Icon(Icons.mail_outline),
                  ),
                  title: Text('@$username'),
                  subtitle: Text(l10n.invitationPending),
                  trailing: admin
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: l10n.cancelInvitation,
                          onPressed: _busy
                              ? null
                              : () => _run(
                                  () => _chats.removeMember(chat.id, username),
                                ),
                        )
                      : null,
                ),
            ],
          ),
          if (!chat.left)
            InfoCard(
              children: [
                ListTile(
                  iconColor: scheme.error,
                  textColor: scheme.error,
                  leading: const Icon(Icons.logout),
                  title: Text(
                    l10n.leaveGroup,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onTap: _busy ? null : _leave,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _memberRow(
    AppLocalizations l10n,
    ColorScheme scheme,
    bool me,
    GroupMember member,
    bool admin,
    bool owner,
  ) {
    final manageable =
        admin && !me && member.role != 'owner' && (owner || !member.admin);
    final role = switch (member.role) {
      'owner' => l10n.roleOwner,
      'admin' => l10n.roleAdmin,
      _ => null,
    };
    return ListTile(
      leading: PersonAvatar(member.username, member.displayName, radius: 24),
      title: Text(
        me ? l10n.me : member.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: member.username.isEmpty ? null : Text('@${member.username}'),
      trailing: role != null
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                role,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : manageable
          ? const Icon(Icons.chevron_right)
          : null,
      onTap: manageable && !_busy ? () => _manage(member, owner: owner) : null,
    );
  }
}
