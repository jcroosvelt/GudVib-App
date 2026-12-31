import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../settings/preferences.dart';
import 'app_lock.dart';
import 'biometrics.dart';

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

  /// True once the owner has proved it: a new code is asked for.
  var _renewing = false;
  String? _help;
  final _again = TextEditingController();
  late final AppLifecycleListener _lifecycle;
  var _asked = false;

  @override
  void initState() {
    super.initState();
    // Offered at once when the phone has it, but only with the application in
    // front: asked from behind, the phone never answers, and refuses every
    // touch of the icon afterwards.
    _lifecycle = AppLifecycleListener(onResume: _biometric);
    WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
  }

  /// Touched by hand: a failure is said, never silent.
  Future<void> _touched() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _help = null);
    final opened = await ref
        .read(lockProvider.notifier)
        .unlockWithBiometrics(l10n.unlock);
    if (!opened && mounted) setState(() => _help = l10n.biometricFailed);
  }

  Future<void> _biometric() async {
    final front = WidgetsBinding.instance.lifecycleState;
    if (!mounted || _asked) return;
    if (front != null && front != AppLifecycleState.resumed) return;
    _asked = true;
    await ref
        .read(lockProvider.notifier)
        .unlockWithBiometrics(AppLocalizations.of(context).unlock);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _input.dispose();
    _again.dispose();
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

  Future<void> _forgotten() async {
    final l10n = AppLocalizations.of(context);
    final proved = await ref
        .read(lockProvider.notifier)
        .proveOwner(l10n.forgotPinProve);
    if (!mounted) return;
    setState(() {
      _help = proved == null ? l10n.forgotPinNoScreenLock : null;
      if (proved == true) {
        _renewing = true;
        _error = null;
        _input.clear();
      }
    });
  }

  Future<void> _renew() async {
    final l10n = AppLocalizations.of(context);
    if (_input.text.length != pinLength) {
      return setState(() => _error = l10n.pinTooShort);
    }
    if (_again.text.length < pinLength) return;
    if (_input.text != _again.text) {
      return setState(() => _error = l10n.pinDifferent);
    }
    // Saving the new code also opens the application.
    await ref.read(lockProvider.notifier).setPin(_input.text);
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
                // The mark of GudVib, unless the icon passes for another app.
                if (disguisedIcon(
                  ref.watch(preferencesProvider.select((p) => p.appIcon)),
                ))
                  const Icon(Icons.lock, size: 56)
                else ...[
                  Image.asset('assets/brand/mark.png', width: 112, height: 112),
                  const Text(
                    'GudVib',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                ],
                const SizedBox(height: Spacing.m),
                if (_renewing) ...[
                  Text(l10n.choosePin, textAlign: TextAlign.center),
                  PinField(controller: _input, label: l10n.pin),
                  PinField(
                    controller: _again,
                    label: l10n.pinAgain,
                    error: _error,
                    onSubmitted: (_) => _renew(),
                  ),
                  const SizedBox(height: Spacing.m),
                  FilledButton(onPressed: _renew, child: Text(l10n.save)),
                ] else ...[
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
                      onPressed: _touched,
                    ),
                  TextButton(
                    onPressed: _forgotten,
                    child: Text(l10n.forgotPin),
                  ),
                  if (_help case final help?)
                    Text(help, textAlign: TextAlign.center),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts [LockScreen] over the app, and locks it once it has been away long
/// enough.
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
      onPause: () => unawaited(ref.read(lockProvider.notifier).leave()),
      onShow: () => unawaited(ref.read(lockProvider.notifier).comeBack()),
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
