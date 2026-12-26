import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../auth/data/auth_repository.dart';
import '../../../features/account/failure_message.dart';
import '../../chats/chats_controller.dart';
import 'person_search.dart';

class NewGroupScreen extends ConsumerStatefulWidget {
  const NewGroupScreen({super.key});

  @override
  ConsumerState<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends ConsumerState<NewGroupScreen> {
  final _name = TextEditingController();
  final _chosen = <String, Person>{};
  var _creating = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _toggle(Person person) => setState(() {
    if (_chosen.remove(person.username) == null) {
      _chosen[person.username] = person;
    }
  });

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _creating = true);
    try {
      final id = await ref
          .read(chatsProvider.notifier)
          .createGroup(_name.text.trim(), _chosen.keys.toList());
      router.pushReplacement(Routes.chat(id));
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ready = ref.watch(chatsProvider).messaging != null;
    return BrandScaffold(
      title: Text(l10n.createGroup),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.m,
              Spacing.m,
              Spacing.m,
              0,
            ),
            child: TextField(
              controller: _name,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.groupName,
                prefixIcon: const Icon(Icons.groups),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          if (_chosen.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
              child: Wrap(
                spacing: Spacing.s,
                children: [
                  for (final person in _chosen.values)
                    InputChip(
                      label: Text(person.displayName),
                      onDeleted: () => _toggle(person),
                    ),
                ],
              ),
            ),
          PersonSearch(
            onTap: _toggle,
            trailing: (person) => Icon(
              _chosen.containsKey(person.username)
                  ? Icons.check_circle
                  : Icons.add_circle_outline,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: FilledButton.icon(
              onPressed:
                  !ready ||
                      _creating ||
                      _chosen.isEmpty ||
                      _name.text.trim().isEmpty
                  ? null
                  : _create,
              icon: _creating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(l10n.createGroup),
            ),
          ),
        ],
      ),
    );
  }
}
