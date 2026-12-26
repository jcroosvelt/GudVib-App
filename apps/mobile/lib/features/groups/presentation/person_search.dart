import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../auth/data/auth_repository.dart';
import '../../../features/account/failure_message.dart';

/// Finds accounts by the start of their username.
class PersonSearch extends ConsumerStatefulWidget {
  const PersonSearch({required this.onTap, this.trailing, super.key});

  final void Function(Person person) onTap;
  final Widget? Function(Person person)? trailing;

  @override
  ConsumerState<PersonSearch> createState() => _PersonSearchState();
}

class _PersonSearchState extends ConsumerState<PersonSearch> {
  Timer? _delay;
  var _query = '';
  List<Person> _results = const [];
  AuthFailureReason? _failure;

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  void _changed(String value) {
    _query = value.trim();
    _delay?.cancel();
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
          _results = found;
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
            autocorrect: false,
            onChanged: _changed,
            decoration: InputDecoration(
              labelText: l10n.usernameLabel,
              prefixText: '@',
              prefixIcon: const Icon(Icons.search),
              helperText: l10n.searchMinimum,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        if (failure != null) Text(failureMessage(l10n, failure)),
        for (final person in _results)
          ListTile(
            leading: Avatar(person.displayName, photo: false),
            title: Text(person.displayName),
            subtitle: Text('@${person.username}'),
            trailing: widget.trailing?.call(person),
            onTap: () => widget.onTap(person),
          ),
      ],
    );
  }
}
