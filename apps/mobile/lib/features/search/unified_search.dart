import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/secure_screen.dart';
import '../../l10n/app_localizations.dart';
import '../account/account_repository.dart';
import '../account/avatars.dart';
import '../account/person_facts.dart';
import '../account/failure_message.dart';
import '../account/report_dialog.dart';
import '../auth/data/auth_repository.dart';
import '../channels/channels_repository.dart';
import '../channels/channels_screens.dart';
import '../chats/chats_controller.dart';
import '../contacts/presentation/contact_tile.dart';
import '../contacts/presentation/my_contacts_screen.dart' show contactsProvider;
import '../settings/preferences.dart';

/// The one search of the application, behind the button at the top and the one
/// that starts a conversation: my contacts, my groups and channels, then
/// everyone on GudVib.
class UnifiedSearch extends ConsumerStatefulWidget {
  const UnifiedSearch({required this.query, this.forCall = false, super.key});

  /// As typed.
  final String query;

  /// Where someone is chosen to be called: people only.
  final bool forCall;

  @override
  ConsumerState<UnifiedSearch> createState() => _UnifiedSearchState();
}

class _UnifiedSearchState extends ConsumerState<UnifiedSearch> {
  Timer? _delay;
  var _query = '';
  var _loading = false;
  List<Person>? _results;
  List<Channel> _channels = const [];
  AuthFailureReason? _failure;

  @override
  void initState() {
    super.initState();
    _changed(widget.query);
  }

  @override
  void didUpdateWidget(UnifiedSearch old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) _changed(widget.query);
  }

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  void _changed(String value) {
    _delay?.cancel();
    _query = normalizeUsername(value);
    _results = null;
    _channels = const [];
    _failure = null;
    // The server refuses shorter searches.
    _loading = _query.length >= 3;
    if (_loading) {
      _delay = Timer(const Duration(milliseconds: 400), () => _search(_query));
    }
  }

  Future<void> _search(String query) async {
    try {
      final results = await ref.read(accountRepositoryProvider).search(query);
      var channels = const <Channel>[];
      // Never send a number or an address to the channel search.
      if (!widget.forCall && !query.contains('@') && !query.startsWith('+')) {
        try {
          channels =
              await ref
                  .read(channelsRepositoryProvider)
                  ?.discover(
                    query,
                    adult: ref.read(preferencesProvider).showAdult,
                  ) ??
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
                PersonFacts(person.username),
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
        ref.invalidate(contactsProvider);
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
    final scheme = Theme.of(context).colorScheme;
    final typed = widget.query.trim().toLowerCase().replaceFirst('@', '');
    bool matches(String text) => text.toLowerCase().contains(typed);
    final contacts = [
      for (final c in ref.watch(contactsProvider).value ?? const <Contact>[])
        if (matches(c.displayName) || matches(c.username)) c,
    ];
    final privateGroups = [
      if (!widget.forCall)
        for (final chat in ref.watch(chatsProvider).conversations)
          if (chat.isGroup && matches(chat.name)) chat,
    ];
    final mine = [
      if (!widget.forCall)
        for (final c
            in ref.watch(myChannelsProvider).value ?? const <Channel>[])
          if (matches(c.name)) c,
    ];
    final publicGroups = [
      for (final c in mine)
        if (c.group) c,
    ];
    final myChannels = [
      for (final c in mine)
        if (!c.group) c,
    ];
    // Already listed above: not a second time.
    final people = [
      for (final p in _results ?? const <Person>[])
        if (!contacts.any((c) => c.username == p.username)) p,
    ];
    final channels = [
      for (final c in _channels)
        if (!mine.any((m) => m.id == c.id)) c,
    ];
    final nothing =
        contacts.isEmpty &&
        privateGroups.isEmpty &&
        mine.isEmpty &&
        people.isEmpty &&
        channels.isEmpty;
    final failure = _failure;

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.m, Spacing.m, Spacing.m, 4),
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    );
    Widget channelTile(Channel channel) => ListTile(
      leading: Avatar(
        channel.name,
        photo: false,
        group: true,
        image: channel.photoBytes,
      ),
      title: Text(channel.name),
      subtitle: Text(
        channel.group
            ? l10n.memberCount(channel.subscribers)
            : l10n.subscriberCount(channel.subscribers),
      ),
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => ChannelScreen(channel.id)),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (contacts.isNotEmpty) section(l10n.searchContactsSection),
        for (final contact in contacts)
          ContactTile(
            contact,
            forCall: widget.forCall,
            onChanged: () => setState(() => _changed(widget.query)),
          ),
        if (privateGroups.isNotEmpty || publicGroups.isNotEmpty)
          section(l10n.searchGroupsSection),
        for (final group in privateGroups)
          ListTile(
            leading: Avatar(group.name, photo: false, group: true),
            title: Text(group.name),
            onTap: () => context.push(Routes.chat(group.id)),
          ),
        for (final group in publicGroups) channelTile(group),
        if (myChannels.isNotEmpty) section(l10n.searchMyChannelsSection),
        for (final channel in myChannels) channelTile(channel),
        section(l10n.searchGlobalSection),
        if (_query.length < 3)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            child: Text(
              l10n.searchHelp,
              style: TextStyle(color: scheme.onSurfaceVariant),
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
                  onPressed: () => setState(() => _changed(widget.query)),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        for (final person in people)
          ListTile(
            leading: PersonAvatar(person.username, person.displayName),
            title: Text(person.displayName),
            subtitle: Text('@${person.username}'),
            onTap: () => _open(person),
          ),
        for (final channel in channels) channelTile(channel),
        if (_results != null && nothing)
          Padding(
            padding: const EdgeInsets.all(Spacing.l),
            child: Text(l10n.nobodyFound, textAlign: TextAlign.center),
          ),
      ],
    );
  }
}
