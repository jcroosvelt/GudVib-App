import 'package:flutter/services.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/failure_message.dart';
import '../../channels/channels_screens.dart';
import 'group_kind_choice.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import 'group_photo.dart';
import 'group_photo_button.dart';
import '../../account/avatars.dart';

/// Creating a group in two steps: who is in it, then its name.
class NewGroupScreen extends ConsumerStatefulWidget {
  const NewGroupScreen({super.key});

  @override
  ConsumerState<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends ConsumerState<NewGroupScreen> {
  final _search = TextEditingController();
  final _name = TextEditingController();
  final _chosen = <String, Person>{};
  Timer? _delay;
  var _query = '';
  List<Person> _found = const [];

  /// The last search the server answered.
  var _answered = '';
  AuthFailureReason? _failure;
  var _naming = false;
  var _creating = false;
  var _photo = '';
  var _anonymous = false;

  @override
  void dispose() {
    _delay?.cancel();
    _search.dispose();
    _name.dispose();
    super.dispose();
  }

  void _changed(String value) {
    final query = value.trim().replaceFirst('@', '').toLowerCase();
    _delay?.cancel();
    setState(() {
      _query = query;
      _found = const [];
      _answered = '';
      _failure = null;
    });
    // The server refuses shorter searches.
    if (query.length < 3) return;
    _delay = Timer(const Duration(milliseconds: 400), () async {
      try {
        final found = await ref.read(accountRepositoryProvider).search(query);
        if (mounted && query == _query) {
          setState(() {
            _found = found;
            _answered = query;
          });
        }
      } on AuthFailure catch (error) {
        if (mounted) setState(() => _failure = error.reason);
      }
    });
  }

  void _toggle(Person person) => setState(() {
    if (_chosen.remove(person.username) == null) {
      _chosen[person.username] = person;
    }
  });

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final photo = await ref.read(pickGroupPhotoProvider)(context);
      if (photo != null && mounted) setState(() => _photo = photo);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.photoUnreadable)));
    }
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _creating = true);
    try {
      final id = await ref
          .read(chatsProvider.notifier)
          .createGroup(
            _name.text.trim(),
            _chosen.keys.toList(),
            photo: _photo,
            anonymous: _anonymous,
          );
      router.pushReplacement(Routes.chat(id));
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.status == 402
                ? l10n.groupLimit
                : failureMessage(l10n, error.reason),
          ),
        ),
      );
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ready = ref.watch(chatsProvider).messaging != null;
    final canCreate = ready && !_creating && _name.text.trim().isNotEmpty;
    return PopScope(
      canPop: !_naming,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _naming = false);
      },
      child: BrandScaffold(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.newGroup),
            Text(
              _naming
                  ? l10n.nameTheGroup
                  : _chosen.isEmpty
                  ? l10n.addMembers
                  : l10n.selectedCount(_chosen.length),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        body: Stack(
          children: [
            if (_naming)
              _nameStep(l10n, scheme)
            else
              Column(
                children: [
                  GroupKindChoice(
                    public: false,
                    onChanged: (_) => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => const NewChannelScreen(group: true),
                      ),
                    ),
                  ),
                  Expanded(child: _membersStep(l10n)),
                ],
              ),
            if (_chosen.isNotEmpty)
              Positioned(
                right: Spacing.m,
                bottom: Spacing.m,
                child: FloatingActionButton(
                  shape: const CircleBorder(),
                  backgroundColor: !_naming || canCreate
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                  foregroundColor: !_naming || canCreate
                      ? scheme.onPrimary
                      : scheme.onSurfaceVariant,
                  tooltip: _naming ? l10n.createGroup : l10n.next,
                  onPressed: !_naming
                      ? () {
                          FocusScope.of(context).unfocus();
                          setState(() => _naming = true);
                        }
                      : canCreate
                      ? _create
                      : null,
                  child: _creating
                      ? const CircularProgressIndicator()
                      : Icon(_naming ? Icons.check : Icons.arrow_forward),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _membersStep(AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    // The people this account already writes to.
    final contacts = [
      for (final chat in ref.watch(chatsProvider).conversations)
        if (!chat.isGroup &&
            (chat.username.contains(_query) ||
                chat.displayName.toLowerCase().contains(_query)))
          Person(username: chat.username, displayName: chat.displayName),
    ];
    final others = [
      for (final person in _found)
        if (person.accepted &&
            !contacts.any((c) => c.username == person.username))
          person,
    ];
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.m, Spacing.m, Spacing.m, 4),
      child: Text(
        title,
        style: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
    Widget row(Person person) {
      final chosen = _chosen.containsKey(person.username);
      return ListTile(
        key: ValueKey(person.username),
        contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.m),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            PersonAvatar(person.username, person.displayName),
            if (chosen)
              Positioned(
                right: -2,
                bottom: -2,
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: scheme.surface,
                  child: Icon(
                    Icons.check_circle,
                    size: 20,
                    color: scheme.primary,
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          person.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        subtitle: Text('@${person.username}'),
        selected: chosen,
        selectedColor: scheme.onSurface,
        selectedTileColor: scheme.primary.withValues(alpha: 0.08),
        onTap: () => _toggle(person),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.m,
            Spacing.m,
            Spacing.m,
            0,
          ),
          child: TextField(
            inputFormatters: [LengthLimitingTextInputFormatter(100)],
            controller: _search,
            autocorrect: false,
            onChanged: _changed,
            decoration: InputDecoration(
              hintText: l10n.searchUsername,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: scheme.surfaceContainerHigh,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (_chosen.isNotEmpty)
          SizedBox(
            height: 92,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(Spacing.s, 12, Spacing.s, 0),
              children: [
                for (final person in _chosen.values)
                  _Chosen(person: person, onRemove: () => _toggle(person)),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              if (contacts.isNotEmpty) section(l10n.yourContacts),
              for (final person in contacts) row(person),
              if (others.isNotEmpty) section(l10n.searchResults),
              for (final person in others) row(person),
              if (_failure case final failure?)
                Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Text(
                    failureMessage(l10n, failure),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (contacts.isEmpty && others.isEmpty && _failure == null)
                Padding(
                  padding: const EdgeInsets.all(Spacing.l),
                  child: Text(
                    _query.length < 3
                        ? l10n.searchMinimum
                        : _answered == _query
                        ? l10n.nobodyFound
                        : '',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _nameStep(AppLocalizations l10n, ColorScheme scheme) => ListView(
    padding: const EdgeInsets.fromLTRB(Spacing.l, Spacing.l, Spacing.l, 88),
    children: [
      GroupPhotoButton(
        name: l10n.newGroup,
        image: _photo.isEmpty ? null : base64.decode(_photo),
        label: l10n.groupPhoto,
        onTap: _creating ? null : _pickPhoto,
      ),
      const SizedBox(height: Spacing.l),
      TextField(
        controller: _name,
        autofocus: true,
        maxLength: 60,
        textAlign: TextAlign.center,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(hintText: l10n.groupName),
      ),
      const SizedBox(height: Spacing.s),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock, size: 14, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              l10n.groupEncrypted,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
      const SizedBox(height: Spacing.s),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.anonymousOwner),
        subtitle: Text(l10n.anonymousOwnerHint),
        value: _anonymous,
        onChanged: _creating ? null : (on) => setState(() => _anonymous = on),
      ),
      const SizedBox(height: Spacing.m),
      Text(
        l10n.memberCount(_chosen.length + 1),
        style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 4,
        runSpacing: 12,
        children: [
          for (final person in _chosen.values)
            _Chosen(person: person, onRemove: null),
        ],
      ),
    ],
  );
}

/// Someone picked for the group: photo and first name.
class _Chosen extends StatelessWidget {
  const _Chosen({required this.person, required this.onRemove});

  final Person person;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: onRemove != null,
      label: person.displayName,
      excludeSemantics: true,
      onTap: onRemove,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onRemove,
        child: SizedBox(
          width: 68,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  PersonAvatar(person.username, person.displayName),
                  if (onRemove != null)
                    Positioned(
                      right: -4,
                      bottom: -2,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: scheme.surface,
                        child: Icon(
                          Icons.cancel,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                person.displayName.split(' ').first,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
