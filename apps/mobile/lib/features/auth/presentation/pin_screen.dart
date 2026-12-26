import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../lock/app_lock.dart';
import '../../lock/lock_screen.dart';
import '../auth_controller.dart';
import '../data/auth_repository.dart';

/// The two-factor code: typed to open the account on a new installation, or
/// chosen (twice) the first time.
class PinScreen extends ConsumerStatefulWidget {
  const PinScreen({super.key});

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen> {
  final _pin = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  var _saving = false;

  @override
  void dispose() {
    _pin.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final auth = ref.read(authProvider.notifier);
    if (_saving || _pin.text.length != pinLength) return;
    if (ref.read(authProvider) is! NeedsNewPin) {
      await auth.signIn(pin: _pin.text);
      return;
    }
    if (_again.text.length != pinLength) return;
    if (_pin.text != _again.text) {
      _again.clear();
      return setState(() => _error = l10n.pinDifferent);
    }
    _saving = true;
    try {
      await auth.choosePin(_pin.text);
    } on AuthFailure {
      if (mounted) setState(() => _error = l10n.serverError);
    }
    _saving = false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(authProvider);
    final choosing = state is NeedsNewPin;
    final failure = state is NeedsPin ? state.failure : null;
    final error = switch (failure) {
      AuthFailureReason.pinWrong => l10n.pinWrong,
      AuthFailureReason.pinLocked => l10n.pinLockedServer,
      _ => _error,
    };
    return BrandScaffold(
      title: Text(l10n.twoFactor),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.l),
        children: [
          const Icon(Icons.verified_user, size: 56),
          const SizedBox(height: Spacing.m),
          Text(
            choosing ? l10n.twoFactorWhy : l10n.twoFactorEnter,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Spacing.m),
          if (state is AuthLoading)
            const Center(child: CircularProgressIndicator())
          else ...[
            PinField(
              controller: _pin,
              label: l10n.pin,
              error: choosing ? null : error,
              onSubmitted: (_) => _submit(),
            ),
            if (choosing)
              PinField(
                controller: _again,
                label: l10n.pinAgain,
                error: error,
                onSubmitted: (_) => _submit(),
              ),
            const SizedBox(height: Spacing.m),
            if (failure == AuthFailureReason.pinResetPending)
              Text(l10n.pinResetPending, textAlign: TextAlign.center),
            FilledButton(onPressed: _submit, child: Text(l10n.continueLabel)),
            if (!choosing) ...[
              TextButton(
                onPressed: () =>
                    ref.read(authProvider.notifier).signIn(forgotPin: true),
                child: Text(l10n.forgotPin),
              ),
              TextButton(
                onPressed: () => ref.read(authProvider.notifier).cancelPin(),
                child: Text(l10n.cancel),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Changes the code from the settings.
Future<void> changeAccountPin(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final current = TextEditingController();
  final next = TextEditingController();
  String? error;
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        Future<void> submit() async {
          if (next.text.length != pinLength ||
              current.text.length != pinLength) {
            return setState(() => error = l10n.pinTooShort);
          }
          try {
            await ref
                .read(authRepositoryProvider)
                .setPin(next.text, currentPin: current.text);
            if (context.mounted) Navigator.pop(context);
          } on AuthFailure catch (failure) {
            if (!context.mounted) return;
            setState(
              () => error = switch (failure.reason) {
                AuthFailureReason.pinWrong => l10n.pinWrong,
                AuthFailureReason.pinLocked => l10n.pinLockedServer,
                _ => l10n.serverError,
              },
            );
          }
        }

        return AlertDialog(
          title: Text(l10n.twoFactor),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.twoFactorWhy),
              PinField(controller: current, label: l10n.currentPin),
              PinField(controller: next, label: l10n.newPin, error: error),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            TextButton(onPressed: submit, child: Text(l10n.save)),
          ],
        );
      },
    ),
  );
}
