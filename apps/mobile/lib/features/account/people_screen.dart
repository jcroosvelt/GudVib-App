import 'package:flutter/services.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/secure_screen.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import '../channels/channels_repository.dart';
import '../channels/channels_screens.dart';
import '../chats/chats_controller.dart';
import 'account_repository.dart';
import 'avatars.dart';
import 'failure_message.dart';
import 'report_dialog.dart';

/// One search for everything: people (by name, username, address or number),
/// one's own groups, and channels.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  Timer? _delay;
  var _query = '';
  var _loading = false;
  List<Person>? _results;
  List<Channel> _channels = const [];
  AuthFailureReason? _failure;

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  void _changed(String value) {
    _delay?.cancel();
    _query = normalizeUsername(value);
    setState(() {
      _results = null;
      _channels = const [];
      _failure = null;
      // The server refuses shorter searches.
      _loading = _query.length >= 3;
    });
    if (_query.length >= 3) {
      _delay = Timer(const Duration(milliseconds: 400), () => _search(_query));
    }
  }

  Future<void> _search(String query) async {
    try {
      final results = await ref.read(accountRepositoryProvider).search(query);
      var channels = const <Channel>[];
      // Never send a number or an address to the channel search.
      if (!query.contains('@') && !query.startsWith('+')) {
        try {
          channels =
              await ref.read(channelsRepositoryProvider)?.discover(query) ??
              const [];
        } on AuthFailure {
          // People are still worth showing.
        }
      }
      // An answer to an older query is dropped.
      if (!mounted || query != _query) return;
      setState(() {
        _results = results;
        _channels = channels;
        _loading = false;
      });
    } on AuthFailure catch (error) {
      if (!mounted || query != _query) return;
      setState(() {
        _failure = error.reason;
        _loading = false;
      });
    }
  }

  Future<void> _open(Person person) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Null demo conversations: writing needs a real, encrypted account.
    final canWrite = ref.read(chatsProvider).messaging != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SecureScreen(
        block: !person.captureAllowed,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              0,
              Spacing.l,
              Spacing.l,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PersonAvatar(person.username, person.displayName, radius: 40),
                const SizedBox(height: Spacing.s),
                Text(
                  person.displayName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text('@${person.username}'),
                if (person.bio != null) ...[
                  const SizedBox(height: Spacing.s),
                  Text(person.bio!, textAlign: TextAlign.center),
                ],
                const SizedBox(height: Spacing.m),
                if (person.accepted && canWrite)
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, 'write'),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(l10n.write),
                  ),
                if (person.link == 'none')
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, 'save'),
                    icon: const Icon(Icons.person_add),
                    label: Text(l10n.requestSend),
                  ),
                if (person.link == 'received') ...[
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, 'save'),
                    icon: const Icon(Icons.check),
                    label: Text(l10n.requestAccept),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, 'end'),
                    child: Text(l10n.requestRefuse),
                  ),
                ],
                if (person.link == 'sent')
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, 'end'),
                    icon: const Icon(Icons.hourglass_top),
                    label: Text(l10n.requestCancel),
                  ),
                const SizedBox(height: Spacing.s),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context, 'block'),
                  icon: const Icon(Icons.block),
                  label: Text(l10n.block),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, 'report'),
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(l10n.report),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'report') {
      await reportPerson(context, ref, person.username);
      return;
    }
    if (choice == 'save' || choice == 'end') {
      try {
        final repository = ref.read(accountRepositoryProvider);
        if (choice == 'end') {
          await repository.removeContact(person.username);
        } else {
          await repository.addContact(person.username);
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                person.link == 'received'
                    ? l10n.requestAccepted
                    : l10n.requestSent,
              ),
            ),
          );
        }
        await _search(_query);
      } on AuthFailure catch (error) {
        messenger.showSnackBar(
          SnackBar(content: Text(failureMessage(l10n, error.reason))),
        );
      }
      return;
    }
    if (choice == 'write') {
      final router = GoRouter.of(context);
      try {
        final id = await ref.read(chatsProvider.notifier).open(person.username);
        router.pushReplacement(Routes.chat(id));
      } on AuthFailure catch (error) {
        messenger.showSnackBar(
          SnackBar(content: Text(failureMessage(l10n, error.reason))),
        );
      }
      return;
    }
    try {
      await ref.read(accountRepositoryProvider).block(person.username);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.blockedDone(person.username))),
      );
      await _search(_query);
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = _failure;
    final results = _results;
    final groups = [
      if (_query.length >= 3)
        for (final chat in ref.watch(chatsProvider).conversations)
          if (chat.isGroup && chat.name.toLowerCase().contains(_query)) chat,
    ];
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.m, Spacing.m, Spacing.m, 4),
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    );
    return BrandScaffold(
      title: Text(l10n.searchTitle),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: TextField(
              inputFormatters: [LengthLimitingTextInputFormatter(100)],
              autofocus: true,
              autocorrect: false,
              onChanged: _changed,
              decoration: InputDecoration(
                labelText: l10n.searchPeople,
                prefixIcon: const Icon(Icons.search),
                helperText: l10n.searchHelp,
                helperMaxLines: 2,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (failure != null)
            Padding(
              padding: const EdgeInsets.all(Spacing.l),
              child: Column(
                children: [
                  Text(failureMessage(l10n, failure)),
                  TextButton(
                    onPressed: () => _changed(_query),
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            ),
          if (results != null &&
              results.isEmpty &&
              groups.isEmpty &&
              _channels.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Spacing.l),
              child: Text(l10n.nobodyFound, textAlign: TextAlign.center),
            ),
          if (results?.isNotEmpty ?? false) section(l10n.searchPeopleSection),
          for (final person in results ?? const <Person>[])
            ListTile(
              leading: PersonAvatar(person.username, person.displayName),
              title: Text(person.displayName),
              subtitle: Text('@${person.username}'),
              onTap: () => _open(person),
            ),
          if (groups.isNotEmpty) section(l10n.searchGroupsSection),
          for (final group in groups)
            ListTile(
              leading: Avatar(group.name, photo: false, group: true),
              title: Text(group.name),
              onTap: () => context.push(Routes.chat(group.id)),
            ),
          if (_channels.isNotEmpty) section(l10n.searchChannelsSection),
          for (final channel in _channels)
            ListTile(
              leading: Avatar(channel.name, photo: false, group: true),
              title: Text(channel.name),
              subtitle: Text(
                channel.group
                    ? l10n.memberCount(channel.subscribers)
                    : l10n.subscriberCount(channel.subscribers),
              ),
              onTap: () => Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChannelScreen(channel.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
