import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../settings/presentation/settings_widgets.dart';
import 'data/battery.dart';

/// Says whether the phone lets notifications in while the application is
/// closed, and asks for it. Shows nothing where the question has no meaning.
class BackgroundRow extends ConsumerStatefulWidget {
  const BackgroundRow({required this.builder, super.key});

  /// Places the row, null where there is none, among its neighbours.
  final Widget Function(Widget? row) builder;

  @override
  ConsumerState<BackgroundRow> createState() => _BackgroundRowState();
}

class _BackgroundRowState extends ConsumerState<BackgroundRow> {
  bool? _free;

  /// The answer is given in the system's screen: look again on the way back.
  late final _resumed = AppLifecycleListener(onResume: _look);

  @override
  void initState() {
    super.initState();
    _resumed;
    _look();
  }

  @override
  void dispose() {
    _resumed.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    final free = await ref.read(batterySavingProvider).free();
    if (mounted) setState(() => _free = free);
  }

  @override
  Widget build(BuildContext context) {
    final free = _free;
    if (free == null) return widget.builder(null);
    final l10n = AppLocalizations.of(context);
    return widget.builder(
      CardRow(
        l10n.backgroundReceive,
        hint: free ? l10n.backgroundAllowed : l10n.backgroundAsk,
        value: free ? l10n.notifOn : l10n.backgroundAllow,
        onTap: free ? null : ref.read(batterySavingProvider).ask,
      ),
    );
  }
}
