import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'data/battery.dart';

/// Says whether the phone lets notifications in while the application is
/// closed, and asks for it. Shows nothing where the question has no meaning.
class BackgroundRow extends ConsumerStatefulWidget {
  const BackgroundRow({super.key});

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
    if (free == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 26),
      leading: Icon(
        free ? Icons.check_circle_outline : Icons.error_outline,
        color: free ? scheme.primary : scheme.error,
      ),
      title: Text(l10n.backgroundReceive),
      subtitle: Text(free ? l10n.backgroundAllowed : l10n.backgroundAsk),
      onTap: free ? null : ref.read(batterySavingProvider).ask,
    );
  }
}
