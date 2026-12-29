import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../account/failure_message.dart';
import '../auth/data/auth_repository.dart';
import 'admin_repository.dart';

/// A page of the administration: what it loads, again after each decision.
class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({
    super.key,
    required this.title,
    required this.path,
    required this.builder,
    this.header,
  });

  final String title;

  /// Read from the server; a change of it reads again.
  final String path;
  final Widget? header;
  final List<Widget> Function(BuildContext context, AdminRow data, AdminAct act)
  builder;

  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

/// Runs a decision, says if it was refused, then reads the page again.
typedef AdminAct = Future<void> Function(
  Future<void> Function(AdminRepository repository) decision,
);

class _AdminPageState extends ConsumerState<AdminPage> {
  AdminRow? _data;
  AuthFailureReason? _failure;
  var _round = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AdminPage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _load();
  }

  Future<void> _load() async {
    final repository = ref.read(adminRepositoryProvider);
    if (repository == null) return;
    // A slow answer to an earlier search must not replace a newer one.
    final round = ++_round;
    try {
      final data = await repository.get(widget.path);
      if (mounted && round == _round) {
        setState(() {
          _data = data;
          _failure = null;
        });
      }
    } on AuthFailure catch (error) {
      if (mounted && round == _round) setState(() => _failure = error.reason);
    }
  }

  Future<void> _act(
    Future<void> Function(AdminRepository repository) decision,
  ) async {
    final repository = ref.read(adminRepositoryProvider);
    if (repository == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      await decision(repository);
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    final failure = _failure;
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(widget.title),
      body: Column(
        children: [
          ?widget.header,
          Expanded(
            child: failure != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: Spacing.m,
                      children: [
                        Text(failureMessage(l10n, failure)),
                        FilledButton(onPressed: _load, child: Text(l10n.retry)),
                      ],
                    ),
                  )
                : data == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.all(Spacing.m),
                      children: widget.builder(context, data, _act),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Nothing to show, said plainly.
class AdminEmpty extends StatelessWidget {
  const AdminEmpty({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Spacing.l * 2),
    child: Column(
      spacing: Spacing.m,
      children: [
        Icon(
          Icons.task_alt,
          size: 56,
          color: Theme.of(context).colorScheme.primary,
        ),
        Text(
          AppLocalizations.of(context).adminNothing,
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

/// A small coloured label.
class AdminTag extends StatelessWidget {
  const AdminTag(this.label, {super.key, this.alert = false});

  final String label;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: alert ? scheme.errorContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: alert
                ? scheme.onErrorContainer
                : scheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}

/// Asks before a decision that others will feel.
Future<bool> adminConfirm(BuildContext context, String question) async {
  final l10n = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(question),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.adminConfirm),
            ),
          ],
        ),
      ) ??
      false;
}
