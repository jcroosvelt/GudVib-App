import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../stories/presentation/status_actions.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/chat_models.dart';
import '../../chats/presentation/chat_options.dart';
import '../../lock/app_lock.dart';
import '../../lock/lock_screen.dart';
import 'group_photo.dart';
import 'group_photo_button.dart';
import 'person_search.dart';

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
    var value = chat.name;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.groupName),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          maxLength: 60,
          onChanged: (text) => value = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, value.trim()),
            child: Text(l10n.editMessage),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || name == chat.name) return;
    await _run(() => _chats.editGroup(chat.id, name: name));
  }

  Future<void> _changePhoto(Conversation chat) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var choose = true;
    if (chat.photo.isNotEmpty) {
      final action = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(l10n.choosePhoto),
                onTap: () => Navigator.pop(sheet, true),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.removePhoto),
                onTap: () => Navigator.pop(sheet, false),
              ),
            ],
          ),
        ),
      );
      if (action == null) return;
      choose = action;
    }
    var photo = '';
    if (choose) {
      try {
        final picked = await ref.read(pickGroupPhotoProvider)();
        if (picked == null) return;
        photo = picked;
      } on Exception {
        messenger.showSnackBar(SnackBar(content: Text(l10n.photoUnreadable)));
        return;
      }
    }
    if (!mounted) return;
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
            Avatar(member.displayName, radius: 34, photo: false),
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

  Future<void> _lock(Conversation chat) async {
    if (chat.locked) {
      // Unlocking needs the code, as from the list.
      if (!await askPin(context, ref)) return;
    } else if (!ref.read(lockProvider).hasPin) {
      if (!await choosePin(context, ref)) return;
    }
    await _chats.edit(chat.id, (c) => c.locked = !chat.locked);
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
                  _QuickAction(
                    icon: Icons.person_add_alt_1,
                    label: l10n.quickAdd,
                    onTap: _busy ? null : _add,
                  ),
                if (!chat.left && chat.maySend(myId))
                  _QuickAction(
                    icon: Icons.add_circle_outline,
                    label: l10n.quickStatus,
                    onTap: () => addStatus(context, ref, group: chat),
                  ),
                _QuickAction(
                  icon: chat.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                  label: chat.pinned ? l10n.quickUnpin : l10n.quickPin,
                  onTap: () =>
                      _chats.edit(chat.id, (c) => c.pinned = !chat.pinned),
                ),
                _QuickAction(
                  icon: chat.favorite ? Icons.star : Icons.star_outline,
                  label: l10n.quickFavorite,
                  selected: chat.favorite,
                  onTap: () =>
                      _chats.edit(chat.id, (c) => c.favorite = !chat.favorite),
                ),
                _QuickAction(
                  icon: chat.locked ? Icons.lock : Icons.lock_open,
                  label: chat.locked ? l10n.quickUnlock : l10n.quickLock,
                  onTap: () => _lock(chat),
                ),
              ],
            ),
          ),
          _Card(
            children: [
              ListTile(
                leading: Icon(Icons.verified_user, color: scheme.primary),
                title: Text(
                  l10n.groupEncrypted,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
          if (admin)
            _Card(
              title: l10n.membersCan,
              children: [
                for (final (label, value, apply) in [
                  (
                    l10n.settingSend,
                    chat.membersCanSend,
                    (bool on) => (on, chat.membersCanAdd, chat.membersCanEdit),
                  ),
                  (
                    l10n.settingAdd,
                    chat.membersCanAdd,
                    (bool on) => (chat.membersCanSend, on, chat.membersCanEdit),
                  ),
                  (
                    l10n.settingEdit,
                    chat.membersCanEdit,
                    (bool on) => (chat.membersCanSend, chat.membersCanAdd, on),
                  ),
                ])
                  SwitchListTile(
                    title: Text(label),
                    value: value,
                    onChanged: _busy
                        ? null
                        : (on) {
                            final (send, add, edit) = apply(on);
                            _run(
                              () => _chats.setGroupSettings(
                                chat.id,
                                membersCanSend: send,
                                membersCanAdd: add,
                                membersCanEdit: edit,
                              ),
                            );
                          },
                  ),
              ],
            ),
          _Card(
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
            _Card(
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
      leading: Avatar(member.displayName, radius: 24, photo: false),
      title: Text(
        me ? l10n.me : member.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text('@${member.username}'),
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

/// One of the round buttons under the group's name.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Semantics(
              button: true,
              selected: selected,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    Icon(icon, color: scheme.primary),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded block of rows.
class _Card extends StatelessWidget {
  const _Card({required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.m, 12, Spacing.m, 0),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title case final title?)
              Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.m, 14, Spacing.m, 2),
                child: Text(
                  title,
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ...children,
          ],
        ),
      ),
    );
  }
}
