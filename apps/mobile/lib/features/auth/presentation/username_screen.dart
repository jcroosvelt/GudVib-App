import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../auth_controller.dart';
import '../data/auth_repository.dart';

class UsernameScreen extends ConsumerStatefulWidget {
  const UsernameScreen({super.key});

  @override
  ConsumerState<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends ConsumerState<UsernameScreen> {
  static const _debounce = Duration(milliseconds: 400);

  final _username = TextEditingController();
  late final TextEditingController _name;
  Timer? _timer;
  UsernameStatus? _status;
  AuthFailureReason? _failure;
  var _checking = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(authProvider);
    _name = TextEditingController(
      text: state is NeedsUsername ? state.suggestedName : null,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _username.dispose();
    _name.dispose();
    super.dispose();
  }

  void _onUsername(String value) {
    _timer?.cancel();
    setState(() {
      _status = null;
      _failure = null;
      _checking = value.isNotEmpty;
    });
    if (value.isEmpty) return;
    _timer = Timer(_debounce, () => _check(value));
  }

  Future<void> _check(String value) async {
    UsernameStatus? status;
    AuthFailureReason? failure;
    try {
      status = isValidUsername(normalizeUsername(value))
          ? await ref.read(authProvider.notifier).checkUsername(value)
          : UsernameStatus.invalid;
    } on AuthFailure catch (error) {
      failure = error.reason;
    }
    // A later keystroke has replaced this question.
    if (!mounted || value != _username.text) return;
    setState(() {
      _status = status;
      _failure = failure;
      _checking = false;
    });
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(authProvider.notifier)
          .createProfile(_username.text, _name.text);
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (error.reason == AuthFailureReason.usernameTaken) {
          _status = UsernameStatus.taken;
        } else {
          _failure = error.reason;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ok = _status == UsernameStatus.available;
    final canSubmit = ok && !_saving && _name.text.trim().isNotEmpty;
    final error = switch (_status) {
      UsernameStatus.taken => l10n.usernameTaken,
      UsernameStatus.reserved => l10n.usernameReserved,
      UsernameStatus.invalid => l10n.usernameInvalid,
      _ => switch (_failure) {
        null => null,
        AuthFailureReason.offline => l10n.serverOffline,
        _ => l10n.serverError,
      },
    };

    return BrandScaffold(
      title: Text(l10n.usernameTitle),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.l),
        children: [
          const SizedBox(height: Spacing.m),
          Text(l10n.usernameIntro, style: theme.textTheme.bodyLarge),
          const SizedBox(height: Spacing.l),
          TextField(
            controller: _username,
            onChanged: _onUsername,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: 30,
            decoration: InputDecoration(
              labelText: l10n.usernameLabel,
              prefixText: '@',
              border: const OutlineInputBorder(),
              errorText: error,
              errorMaxLines: 3,
              helperText: ok ? l10n.usernameAvailable : l10n.usernameRules,
              helperMaxLines: 3,
              suffixIcon: _checking
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : ok
                  ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                  : null,
            ),
          ),
          const SizedBox(height: Spacing.m),
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            maxLength: 50,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.displayNameLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: Spacing.l),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: canSubmit ? _submit : null,
            child: Text(l10n.continueLabel),
          ),
        ],
      ),
    );
  }
}
