import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import 'failure_message.dart';

/// Loading, error with retry, then the content.
class LoadedBody<T extends Object> extends StatefulWidget {
  const LoadedBody({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<LoadedBody<T>> createState() => LoadedBodyState<T>();
}

class LoadedBodyState<T extends Object> extends State<LoadedBody<T>> {
  T? _value;
  AuthFailureReason? _failure;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => _failure = null);
    try {
      final value = await widget.load();
      if (mounted) setState(() => _value = value);
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _failure = error.reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final failure = _failure;
    final value = _value;
    if (failure != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(failureMessage(l10n, failure)),
            const SizedBox(height: Spacing.m),
            FilledButton(onPressed: load, child: Text(l10n.retry)),
          ],
        ),
      );
    }
    return value == null
        ? const Center(child: CircularProgressIndicator())
        : widget.builder(context, value);
  }
}
