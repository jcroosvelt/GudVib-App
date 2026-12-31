import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import '../settings/presentation/settings_widgets.dart';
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

/// My private details, each entered where it is touched. This is the only
/// place where they are typed.
class PersonalDetailsRows extends ConsumerWidget {
  const PersonalDetailsRows({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final loaded = ref.watch(detailsProvider);
    final details = loaded.value;
    if (details == null) {
      final error = loaded.error;
      return Padding(
        padding: const EdgeInsets.all(Spacing.l),
        child: error == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Text(
                    failureMessage(
                      l10n,
                      error is AuthFailure
                          ? error.reason
                          : AuthFailureReason.server,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(detailsProvider),
                    child: Text(l10n.retry),
                  ),
                ],
              ),
      );
    }

    // Saving sends every detail: the others are sent back as they are.
    Future<void> save(Details Function(Details) change) async {
      await ref.read(accountRepositoryProvider).saveDetails(change(details));
      ref.invalidate(detailsProvider);
    }

    Future<void> saveNow(Details Function(Details) change) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await save(change);
      } on AuthFailure catch (error) {
        messenger.showSnackBar(
          SnackBar(content: Text(failureMessage(l10n, error.reason))),
        );
      }
    }

    String shown(String value) => value.isEmpty ? l10n.notSpecified : value;

    Widget eye(String field) {
      final on = details.shown.contains(field);
      return IconButton(
        tooltip: on ? l10n.shownOnProfile : l10n.hiddenFromProfile,
        isSelected: on,
        icon: const Icon(Icons.visibility_off_outlined),
        selectedIcon: Icon(Icons.visibility, color: scheme.primary),
        onPressed: () => saveNow(
          (d) => d.copyWith(
            shown: {...d.shown.where((f) => f != field), if (!on) field},
          ),
        ),
      );
    }

    SettingsRow text(
      String field,
      IconData icon,
      String label,
      String value, {
      required int max,
      required TextInputType type,
      required Details Function(Details, String) change,
      String? Function(String)? check,
    }) => SettingsRow(
      icon: icon,
      label: label,
      value: shown(value),
      trailing: value.isEmpty ? null : eye(field),
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => _FieldDialog(
          label: label,
          initial: value,
          max: max,
          type: type,
          check: check,
          save: (typed) => save((d) => change(d, typed)),
        ),
      ),
    );

    final birth = DateTime.tryParse(details.birthDate);

    Future<void> pickBirthDate() async {
      final now = DateTime.now();
      final picked = await showDatePicker(
        context: context,
        initialDate: birth ?? DateTime(now.year - 20),
        firstDate: DateTime(1901),
        lastDate: now,
        initialDatePickerMode: DatePickerMode.year,
      );
      if (picked == null) return;
      await saveNow((d) => d.copyWith(birthDate: isoDay(picked)));
    }

    Future<void> pickSituation() async {
      final picked = await showDialog<String>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: Text(l10n.situation),
          children: [
            for (final value in ['', ...Details.situations])
              ListTile(
                title: Text(situationName(l10n, value)),
                trailing: value == details.situation
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(dialog, value),
              ),
          ],
        ),
      );
      if (picked == null) return;
      await saveNow((d) => d.copyWith(situation: picked));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(l10n.personalInfo),
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 0, 26, Spacing.s),
          child: Text(
            l10n.personalInfoPrivate,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
        ),
        text(
          'firstName',
          Icons.badge_outlined,
          l10n.firstName,
          details.firstName,
          max: 60,
          type: TextInputType.name,
          change: (d, v) => d.copyWith(firstName: v),
        ),
        text(
          'lastName',
          Icons.badge_outlined,
          l10n.lastName,
          details.lastName,
          max: 60,
          type: TextInputType.name,
          change: (d, v) => d.copyWith(lastName: v),
        ),
        SettingsRow(
          icon: Icons.cake_outlined,
          label: l10n.birthDate,
          value: birth == null
              ? l10n.notSpecified
              : MaterialLocalizations.of(context).formatFullDate(birth),
          onTap: pickBirthDate,
          trailing: birth == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.delete,
                      icon: const Icon(Icons.close),
                      onPressed: () =>
                          saveNow((d) => d.copyWith(birthDate: '')),
                    ),
                    eye('birthDate'),
                  ],
                ),
        ),
        text(
          'contactEmail',
          Icons.mail_outline,
          l10n.email,
          details.contactEmail,
          max: 254,
          type: TextInputType.emailAddress,
          change: (d, v) => d.copyWith(contactEmail: v),
          check: (v) => v.isEmpty || _looksLikeEmail.hasMatch(v)
              ? null
              : l10n.emailInvalid,
        ),
        SettingsRow(
          icon: Icons.phone_outlined,
          label: l10n.phoneNumber,
          value: details.phoneEnd.isEmpty
              ? l10n.notSpecified
              : '•••• ${details.phoneEnd}',
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => _FieldDialog(
              label: l10n.phoneNumber,
              initial: '',
              max: 30,
              type: TextInputType.phone,
              hint: '+509 …',
              helper: details.phoneEnd.isEmpty
                  ? l10n.phoneHint
                  : l10n.phoneSaved(details.phoneEnd),
              check: (v) {
                final phone = v
                    .replaceAll(RegExp(r'[\s().-]'), '')
                    .replaceFirst(RegExp('^00'), '+');
                return phone.isEmpty || _looksLikePhone.hasMatch(phone)
                    ? null
                    : l10n.phoneInvalid;
              },
              // Left empty, the saved number stays.
              save: (typed) async {
                if (typed.isEmpty) return;
                await save((d) => d.copyWith(phone: typed));
              },
              remove: details.phoneEnd.isEmpty
                  ? null
                  : () => save((d) => d.copyWith(phone: '')),
            ),
          ),
        ),
        text(
          'city',
          Icons.location_on_outlined,
          l10n.city,
          details.city,
          max: 80,
          type: TextInputType.streetAddress,
          change: (d, v) => d.copyWith(city: v),
        ),
        SettingsRow(
          icon: Icons.favorite_outline,
          label: l10n.situation,
          value: situationName(l10n, details.situation),
          onTap: pickSituation,
          trailing: details.situation.isEmpty ? null : eye('situation'),
        ),
      ],
    );
  }
}

/// One detail to type. It stays open, with what was typed, if saving fails.
class _FieldDialog extends StatefulWidget {
  const _FieldDialog({
    required this.label,
    required this.initial,
    required this.max,
    required this.type,
    required this.save,
    this.check,
    this.hint,
    this.helper,
    this.remove,
  });

  final String label;
  final String initial;
  final int max;
  final TextInputType type;
  final Future<void> Function(String value) save;
  final String? Function(String value)? check;
  final String? hint;
  final String? helper;
  final Future<void> Function()? remove;

  @override
  State<_FieldDialog> createState() => _FieldDialogState();
}

class _FieldDialogState extends State<_FieldDialog> {
  late final _value = TextEditingController(text: widget.initial);
  String? _error;
  var _saving = false;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Future<void> _apply(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) navigator.pop();
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = failureMessage(l10n, error.reason);
      });
    }
  }

  void _submit() {
    if (_saving) return;
    final typed = _value.text.trim();
    final wrong = widget.check?.call(typed);
    if (wrong != null) {
      setState(() => _error = wrong);
      return;
    }
    _apply(() => widget.save(typed));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.label),
      content: TextField(
        controller: _value,
        autofocus: true,
        keyboardType: widget.type,
        textCapitalization: widget.type == TextInputType.name
            ? TextCapitalization.words
            : TextCapitalization.none,
        inputFormatters: [LengthLimitingTextInputFormatter(widget.max)],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: widget.hint,
          helperText: widget.helper,
          helperMaxLines: 3,
          errorText: _error,
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        if (widget.remove case final remove?)
          TextButton(
            onPressed: _saving ? null : () => _apply(remove),
            child: Text(l10n.delete),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// A day as the server writes it: 2001-05-09.
String isoDay(DateTime day) =>
    '${day.year}-${'${day.month}'.padLeft(2, '0')}-'
    '${'${day.day}'.padLeft(2, '0')}';
