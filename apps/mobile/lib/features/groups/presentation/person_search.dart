import 'package:flutter/services.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import '../../../features/account/failure_message.dart';
import '../../account/avatars.dart';

/// Finds accounts by the start of their username.
class PersonSearch extends ConsumerStatefulWidget {
  const PersonSearch({
    required this.onTap,
    this.trailing,
    this.exclude = const {},
    super.key,
  });

  /// Usernames not to offer.
  final Set<String> exclude;

  final void Function(Person person) onTap;
  final Widget? Function(Person person)? trailing;

  @override
  ConsumerState<PersonSearch> createState() => _PersonSearchState();
}

class _PersonSearchState extends ConsumerState<PersonSearch> {
  final _text = TextEditingController();
  Timer? _delay;
  var _query = '';

  /// The last search the server answered.
  var _answered = '';
  List<Person> _results = const [];
  AuthFailureReason? _failure;

  @override
  void dispose() {
    _delay?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _query = value.trim();
    _delay?.cancel();
    _answered = '';
    // The server refuses shorter searches.
    if (_query.length < 3) {
      setState(() => _results = const []);
      return;
    }
    _delay = Timer(const Duration(milliseconds: 400), () async {
      final query = _query;
      try {
        final found = await ref.read(accountRepositoryProvider).search(query);
        if (!mounted || query != _query) return;
        setState(() {
          // Only contacts can be added.
          _results = [
            for (final person in found)
              if (person.accepted) person,
          ];
          _answered = query;
          _failure = null;
        });
      } on AuthFailure catch (error) {
        if (mounted) setState(() => _failure = error.reason);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = _failure;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(Spacing.m),
          child: TextField(
            inputFormatters: [LengthLimitingTextInputFormatter(100)],
            controller: _text,
            autocorrect: false,
            onChanged: _changed,
            decoration: InputDecoration(
              hintText: l10n.searchUsername,
              helperText: l10n.searchMinimum,
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHigh,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (failure != null)
          Text(failureMessage(l10n, failure))
        else if (_query.length >= 3 && _answered == _query && _results.isEmpty)
          Text(l10n.nobodyFound),
        for (final person in [
          // Without a search, the people this account already writes to.
          if (_query.length < 3)
            for (final chat in ref.watch(chatsProvider).conversations)
              if (!chat.isGroup)
                Person(username: chat.username, displayName: chat.displayName),
          ..._results,
        ].where((p) => !widget.exclude.contains(p.username)))
          ListTile(
            leading: PersonAvatar(person.username, person.displayName),
            title: Text(person.displayName),
            subtitle: Text('@${person.username}'),
            trailing: widget.trailing?.call(person),
            onTap: () => widget.onTap(person),
          ),
      ],
    );
  }
}
