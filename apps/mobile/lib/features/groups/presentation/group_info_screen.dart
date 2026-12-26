import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../chats/presentation/chat_options.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/auth_repository.dart';
import '../../../features/account/failure_message.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/chat_models.dart';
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
    await _run(() => _chats.renameGroup(chat.id, name));
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final username = await showDialog<String>(
      context: context,
      builder: (context) => Dialog(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: Spacing.m),
              Text(
                l10n.addMember,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              SizedBox(
                width: 360,
                child: PersonSearch(
                  onTap: (person) => Navigator.pop(context, person.username),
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

  Future<void> _memberAction(String action, GroupMember member) async {
    final l10n = AppLocalizations.of(context);
    switch (action) {
      case 'promote':
        await _run(
          () => _chats.setRole(widget.chatId, member.username, 'admin'),
        );
      case 'demote':
        await _run(
          () => _chats.setRole(widget.chatId, member.username, 'member'),
        );
      case 'remove':
        if (await confirm(
          context,
          l10n.removeMember,
          l10n.removeMemberQuestion(member.displayName),
          l10n.removeMember,
        )) {
          await _run(() => _chats.removeMember(widget.chatId, member.username));
        }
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
    final owner = mine?.role == 'owner';
    String role(GroupMember member) => switch (member.role) {
      'owner' => l10n.roleOwner,
      'admin' => l10n.roleAdmin,
      _ => '',
    };
    return BrandScaffold(
      title: Text(l10n.groupInfo),
      body: ListView(
        children: [
          if (_busy) const LinearProgressIndicator(),
          const SizedBox(height: Spacing.m),
          Center(child: Avatar(chat.displayName, radius: 44, group: true)),
          const SizedBox(height: Spacing.s),
          Text(
            chat.displayName,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            l10n.memberCount(chat.members.length),
            textAlign: TextAlign.center,
          ),
          if (admin) ...[
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.renameGroup),
              onTap: _busy ? null : () => _rename(chat),
            ),
            ListTile(
              leading: const Icon(Icons.person_add_alt),
              title: Text(l10n.addMember),
              onTap: _busy ? null : _add,
            ),
          ],
          const Divider(),
          for (final MapEntry(:key, value: member) in chat.members.entries)
            ListTile(
              leading: Avatar(member.displayName, photo: false),
              title: Text(
                key == myId ? l10n.me : member.displayName,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text('@${member.username}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(role(member)),
                  if (admin &&
                      key != myId &&
                      member.role != 'owner' &&
                      (owner || !member.admin))
                    PopupMenuButton<String>(
                      tooltip: l10n.more,
                      enabled: !_busy,
                      onSelected: (action) => _memberAction(action, member),
                      itemBuilder: (context) => [
                        if (owner)
                          PopupMenuItem(
                            value: member.admin ? 'demote' : 'promote',
                            child: Text(
                              member.admin ? l10n.removeAdmin : l10n.makeAdmin,
                            ),
                          ),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text(l10n.removeMember),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          for (final username in chat.invited)
            ListTile(
              leading: const Icon(Icons.mail_outline),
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
          const Divider(),
          if (!chat.left)
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(l10n.leaveGroup),
              onTap: _busy ? null : _leave,
            ),
        ],
      ),
    );
  }
}
