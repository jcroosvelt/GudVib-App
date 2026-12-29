import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import 'account_repository.dart';
import 'failure_message.dart';

final _looksLikePhone = RegExp(r'^\+[1-9][0-9]{7,14}$');
final _looksLikeEmail = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String situationName(AppLocalizations l10n, String value) => switch (value) {
  'single' => l10n.situationSingle,
  'relationship' => l10n.situationRelationship,
  'married' => l10n.situationMarried,
  'other' => l10n.reportOther,
  _ => l10n.notSpecified,
};

final detailsProvider = FutureProvider.autoDispose<Details>(
  (ref) => ref.watch(accountRepositoryProvider).details(),
  retry: (_, _) => null,
);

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
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  var _phoneEnd = '';
  var _removePhone = false;
  final _city = TextEditingController();
  var _birthDate = '';
  var _situation = '';
  var _saving = false;
  String? _error;

  /// False until the private details are here: saving before that would erase
  /// them.
  var _detailsReady = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await ref.read(accountRepositoryProvider).details();
      if (!mounted) return;
      setState(() {
        _firstName.text = d.firstName;
        _lastName.text = d.lastName;
        _email.text = d.contactEmail;
        _phoneEnd = d.phoneEnd;
        _city.text = d.city;
        _birthDate = d.birthDate;
        _situation = d.situation;
        _detailsReady = true;
      });
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _error = failureMessage(AppLocalizations.of(context), error.reason),
      );
    }
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_birthDate) ?? DateTime(now.year - 20),
      firstDate: DateTime(1901),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked == null) return;
    setState(
      () => _birthDate =
          '${picked.year}-${'${picked.month}'.padLeft(2, '0')}-'
          '${'${picked.day}'.padLeft(2, '0')}',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _phone.dispose();
    _city.dispose();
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
      if (_detailsReady) {
        await ref
            .read(accountRepositoryProvider)
            .saveDetails(
              Details(
                firstName: _firstName.text.trim(),
                lastName: _lastName.text.trim(),
                birthDate: _birthDate,
                contactEmail: _email.text.trim(),
                phone: _phone.text.trim().isNotEmpty
                    ? _phone.text.trim()
                    : _removePhone
                    ? ''
                    : null,
                city: _city.text.trim(),
                situation: _situation,
              ),
            );
        ref.invalidate(detailsProvider);
      }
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
              controller: _bio,
              maxLength: 160,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l10n.bio,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_detailsReady) ...[
              const SizedBox(height: Spacing.s),
              Text(
                l10n.personalInfo,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                l10n.personalInfoPrivate,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: Spacing.m),
              for (final (controller, label, max, type) in [
                (_firstName, l10n.firstName, 60, TextInputType.name),
                (_lastName, l10n.lastName, 60, TextInputType.name),
                (_city, l10n.city, 80, TextInputType.streetAddress),
                (_email, l10n.email, 254, TextInputType.emailAddress),
              ]) ...[
                TextFormField(
                  controller: controller,
                  maxLength: max,
                  keyboardType: type,
                  decoration: InputDecoration(
                    labelText: label,
                    counterText: '',
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      controller == _email &&
                          (value ?? '').trim().isNotEmpty &&
                          !_looksLikeEmail.hasMatch(value!.trim())
                      ? l10n.emailInvalid
                      : null,
                ),
                const SizedBox(height: Spacing.m),
              ],
              TextFormField(
                controller: _phone,
                maxLength: 30,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: l10n.phoneNumber,
                  hintText: '+509 …',
                  counterText: '',
                  helperText: _phoneEnd.isNotEmpty && !_removePhone
                      ? l10n.phoneSaved(_phoneEnd)
                      : l10n.phoneHint,
                  helperMaxLines: 3,
                  border: const OutlineInputBorder(),
                  suffixIcon: _phoneEnd.isEmpty || _removePhone
                      ? const Icon(Icons.phone_outlined)
                      : IconButton(
                          tooltip: l10n.delete,
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _removePhone = true),
                        ),
                ),
                validator: (value) {
                  final phone = (value ?? '')
                      .replaceAll(RegExp(r'[\s().-]'), '')
                      .replaceFirst(RegExp('^00'), '+');
                  return phone.isEmpty || _looksLikePhone.hasMatch(phone)
                      ? null
                      : l10n.phoneInvalid;
                },
              ),
              const SizedBox(height: Spacing.m),
              InkWell(
                onTap: _pickBirthDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: l10n.birthDate,
                    border: const OutlineInputBorder(),
                    suffixIcon: _birthDate.isEmpty
                        ? const Icon(Icons.event)
                        : IconButton(
                            tooltip: l10n.removePhoto,
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _birthDate = ''),
                          ),
                  ),
                  child: Text(_birthDate.isEmpty ? '' : _birthDate),
                ),
              ),
              const SizedBox(height: Spacing.m),
              DropdownButtonFormField<String>(
                initialValue: _situation,
                decoration: InputDecoration(
                  labelText: l10n.situation,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(value: '', child: Text(l10n.notSpecified)),
                  for (final value in Details.situations)
                    DropdownMenuItem(
                      value: value,
                      child: Text(situationName(l10n, value)),
                    ),
                ],
                onChanged: (value) => _situation = value ?? '',
              ),
              const SizedBox(height: Spacing.m),
            ],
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
