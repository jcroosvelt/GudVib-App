// Keeps the copy on the phone up to date, and offers it once: without a chosen
// folder, removing the application would lose the conversations.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../chats/chats_controller.dart';
import 'data/phone_copy.dart';

class CopySync extends ConsumerStatefulWidget {
  const CopySync({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<CopySync> createState() => _CopySyncState();
}

class _CopySyncState extends ConsumerState<CopySync> {
  @override
  Widget build(BuildContext context) => widget.child;

  /// The copy is written when the application is left.
  late final _left = AppLifecycleListener(onHide: _save);
  ProviderSubscription<PhoneCopy?>? _ready;

  @override
  void initState() {
    super.initState();
    _left;
    _ready = ref.listenManual(phoneCopyProvider, (_, copy) {
      if (copy != null) unawaited(_start(copy));
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _left.dispose();
    _ready?.close();
    super.dispose();
  }

  void _save() {
    final copy = ref.read(phoneCopyProvider);
    if (copy != null) unawaited(_quietly(copy.save));
  }

  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Exception {
      // The backup screen says when the last copy was made.
    }
  }

  Future<void> _start(PhoneCopy copy) => _quietly(() async {
    final status = await copy.status();
    if (status.folder != null) return copy.save();
    final asked = 'gudvib.copy.asked.${copy.messaging.userId}';
    if (await copy.store.read(asked) != null) return;
    final context = widget.router.routerDelegate.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await copy.store.write(asked, '1');
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.phoneCopyTitle),
        content: SingleChildScrollView(
          child: Text('${l10n.phoneCopyExplain}\n\n${l10n.phoneCopyHint}'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.phoneCopyLater),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.phoneCopyChoose),
          ),
        ],
      ),
    );
    if (yes != true) return;
    if (context.mounted) await chooseCopyFolder(context, ref, copy);
  });
}

/// Asks for the folder and brings back what it holds. True once it is in use.
Future<bool> chooseCopyFolder(
  BuildContext context,
  WidgetRef ref,
  PhoneCopy copy,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final added = await copy.choose();
    if (added == null) return false;
    if (added > 0) {
      await ref.read(chatsProvider.notifier).refresh();
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.backupRestored(added))),
      );
    }
    return true;
  } on Exception {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.phoneCopyFailed)));
    return false;
  }
}
