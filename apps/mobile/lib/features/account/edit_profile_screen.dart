import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import 'failure_message.dart';

/// What others see: name shown, pseudo, biography.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final Account? _account = switch (ref.read(authProvider)) {
    SignedIn(:final account) => account,
    _ => null,
  };
  late final _name = TextEditingController(text: _account?.displayName);
  late final _username = TextEditingController(text: _account?.username);
  late final _bio = TextEditingController(text: _account?.bio);
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .updateProfile(
            displayName: _name.text,
            username: _username.text,
            bio: _bio.text,
          );
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.saved)));
      context.pop();
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = failureMessage(l10n, error.reason);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      title: Text(l10n.editProfile),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(Spacing.l),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 50,
              decoration: InputDecoration(
                labelText: l10n.displayNameLabel,
                border: const OutlineInputBorder(),
              ),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? l10n.displayNameRequired
                  : null,
            ),
            const SizedBox(height: Spacing.s),
            TextFormField(
              controller: _username,
              autocorrect: false,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: l10n.usernameLabel,
                prefixText: '@',
                helperText: l10n.usernameChangeRule,
                helperMaxLines: 2,
                border: const OutlineInputBorder(),
              ),
              validator: (value) =>
                  isValidUsername(normalizeUsername(value ?? ''))
                  ? null
                  : l10n.usernameInvalid,
            ),
            const SizedBox(height: Spacing.s),
            TextFormField(
              textCapitalization: TextCapitalization.sentences,
              controller: _bio,
              maxLength: 160,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l10n.bio,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Spacing.s),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: Spacing.s),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
