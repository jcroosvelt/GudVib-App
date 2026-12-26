import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import 'app_lock.dart';

/// Four digits, typed hidden. The fourth one submits.
class PinField extends StatelessWidget {
  const PinField({
    super.key,
    required this.controller,
    required this.label,
    this.error,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? error;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: true,
    obscureText: true,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(pinLength),
    ],
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 28, letterSpacing: 12),
    decoration: InputDecoration(labelText: label, errorText: error),
    onChanged: (value) {
      if (value.length == pinLength) onSubmitted?.call(value);
    },
    onSubmitted: onSubmitted,
  );
}

/// Asks for the PIN, to open a locked conversation or change the lock.
Future<bool> askPin(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  if (await ref.read(lockProvider.notifier).confirmBiometric(l10n.unlock)) {
    return true;
  }
  if (!context.mounted) return false;
  final input = TextEditingController();
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        Future<void> submit() async {
          final result = await ref
              .read(lockProvider.notifier)
              .check(input.text);
          if (!context.mounted) return;
          if (result == PinResult.ok) return Navigator.pop(context, true);
          setState(
            () =>
                error = result == PinResult.wait ? l10n.pinWait : l10n.pinWrong,
          );
        }

        return AlertDialog(
          content: PinField(
            controller: input,
            label: l10n.pin,
            error: error,
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            TextButton(onPressed: submit, child: Text(l10n.unlock)),
          ],
        );
      },
    ),
  );
  return ok == true;
}

/// Creates a PIN, typed twice.
Future<bool> choosePin(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final first = TextEditingController();
  final second = TextEditingController();
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        Future<void> submit() async {
          if (first.text.length != pinLength) {
            return setState(() => error = l10n.pinTooShort);
          }
          if (second.text.length < pinLength) return;
          if (first.text != second.text) {
            return setState(() => error = l10n.pinDifferent);
          }
          await ref.read(lockProvider.notifier).setPin(first.text);
          if (context.mounted) Navigator.pop(context, true);
        }

        return AlertDialog(
          title: Text(l10n.choosePin),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PinField(controller: first, label: l10n.pin),
              PinField(
                controller: second,
                label: l10n.pinAgain,
                error: error,
                onSubmitted: (_) => submit(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            TextButton(onPressed: submit, child: Text(l10n.save)),
          ],
        );
      },
    ),
  );
  return ok == true;
}

/// Covers the whole app while it is locked.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _input = TextEditingController();
  String? _error;
  var _forgot = false;

  @override
  void initState() {
    super.initState();
    // Offered at once when the phone has it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
  }

  Future<void> _biometric() async {
    if (!mounted) return;
    await ref
        .read(lockProvider.notifier)
        .unlockWithBiometrics(AppLocalizations.of(context).unlock);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final result = await ref.read(lockProvider.notifier).unlock(_input.text);
    if (!mounted || result == PinResult.ok) return;
    _input.clear();
    setState(
      () => _error = result == PinResult.wait ? l10n.pinWait : l10n.pinWrong,
    );
  }

  /// Without the PIN, the only way in erases what it protected.
  Future<void> _erase() async {
    await ref.read(authProvider.notifier).signOut();
    await const FlutterSecureStorage().deleteAll();
    await ref.read(lockProvider.notifier).remove();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Spacing.l),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock, size: 56),
                const SizedBox(height: Spacing.m),
                PinField(
                  controller: _input,
                  label: l10n.pin,
                  error: _error,
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Spacing.m),
                FilledButton(onPressed: _submit, child: Text(l10n.unlock)),
                if (ref.watch(lockProvider).biometric)
                  IconButton(
                    iconSize: 56,
                    tooltip: l10n.biometric,
                    icon: const Icon(Icons.fingerprint),
                    onPressed: _biometric,
                  ),
                if (_forgot) ...[
                  const SizedBox(height: Spacing.m),
                  Text(l10n.forgotPinWarning, textAlign: TextAlign.center),
                  TextButton(onPressed: _erase, child: Text(l10n.eraseAll)),
                ] else
                  TextButton(
                    onPressed: () => setState(() => _forgot = true),
                    child: Text(l10n.forgotPin),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts [LockScreen] over the app, and locks it when it goes to the background.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onPause: () => ref.read(lockProvider.notifier).lock(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(lockProvider).locked;
    return Stack(
      children: [
        // Kept alive, but neither seen nor reachable.
        Offstage(offstage: locked, child: widget.child),
        if (locked)
          // Its own overlay: text fields and dialogs need one.
          Positioned.fill(
            child: Overlay(
              initialEntries: [
                OverlayEntry(builder: (_) => const LockScreen()),
              ],
            ),
          ),
      ],
    );
  }
}
