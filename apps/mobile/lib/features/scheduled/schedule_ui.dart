// A long press on a send button: choose when it leaves, and see or take back
// what waits.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/card_art.dart';
import '../../l10n/app_localizations.dart';
import '../chats/data/chat_models.dart';
import '../chats/chats_controller.dart';
import '../chats/data/messaging.dart';
import '../delivery/delivery.dart';
import '../media/data/media_models.dart';
import '../premium/premium.dart';
import 'scheduled.dart';

String scheduleRepeatName(AppLocalizations l10n, int everyDays) =>
    switch (everyDays) {
      0 => l10n.scheduleOnce,
      1 => l10n.scheduleDaily,
      _ => l10n.scheduleEvery(everyDays),
    };

String scheduleWhen(BuildContext context, DateTime at) =>
    '${MaterialLocalizations.of(context).formatMediumDate(at)} · '
    '${TimeOfDay.fromDateTime(at).format(context)}';

/// The day, the hour, then how often. Null if given up.
Future<Schedule?> pickSchedule(
  BuildContext context, {
  bool repeats = true,
}) async {
  // Asked for now, so that it is there once the hour is chosen.
  ProviderScope.containerOf(context, listen: false).read(deviceZoneProvider);
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final now = DateTime.now();
  final soon = now.add(const Duration(hours: 1));
  final day = await showDatePicker(
    context: context,
    helpText: l10n.scheduleSend,
    initialDate: soon,
    firstDate: now,
    lastDate: now.add(const Duration(days: 365)),
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    helpText: l10n.scheduleSend,
    initialTime: TimeOfDay.fromDateTime(soon),
  );
  if (time == null || !context.mounted) return null;
  final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  if (!at.isAfter(DateTime.now())) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.scheduleInPast)));
    return null;
  }
  if (!repeats) return (at: at, everyDays: 0);
  final every = await showDialog<int>(
    context: context,
    builder: (dialog) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardArt(
                CardScene.capsule,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 60, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        l10n.scheduleSend,
                        style: const TextStyle(
                          color: Color(0xD9FFFFFF),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        scheduleWhen(dialog, at),
                        style: const TextStyle(
                          color: Color(0xFFFFD98A),
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (final (i, value) in scheduleRepeats.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Material(
                    color: choiceColors[i].withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: choiceColors[i],
                        foregroundColor: Colors.white,
                        child: value == 0
                            ? const Icon(Icons.send, size: 18)
                            : Text(
                                '$value',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                      title: Text(
                        scheduleRepeatName(l10n, value),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: value > 0
                          ? const Icon(
                              Icons.workspace_premium,
                              color: Color(0xFFF5B301),
                            )
                          : null,
                      onTap: () => Navigator.pop(dialog, value),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  if (every == null) return null;
  if (every > 0 && !premiumActive) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.premiumOnly(l10n.scheduleRepeating))),
    );
    return null;
  }
  return (at: at, everyDays: every);
}

/// Keeps it for its hour: it is handed to the server at once, or as soon as
/// the network is back.
Future<bool> keepForLater(
  BuildContext context,
  ScheduledKind kind,
  String target,
  Schedule schedule, {
  String text = '',
  Map<String, Object?> options = const {},
  List<MediaDraft> media = const [],
  Voice? voice,
  void Function(String id)? onKept,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final when = scheduleWhen(context, schedule.at);
  final container = ProviderScope.containerOf(context, listen: false);
  final store = container.read(scheduledStoreProvider);
  if (store == null) return false;
  final ScheduledSend item;
  try {
    item = await store.add(
      kind,
      target,
      schedule,
      text: text,
      options: {...options, 'zone': ?container.read(deviceZoneProvider).value},
      media: media,
      voice: voice,
    );
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(l10n.scheduleFailed)));
    return false;
  }
  onKept?.call(item.id);
  container.invalidate(scheduledProvider);
  messenger.showSnackBar(SnackBar(content: Text(l10n.scheduledFor(when))));
  final chats = container.read(chatsProvider.notifier);
  final wake = container.read(wakeProvider);
  unawaited(
    chats.handScheduled().then((done) async {
      // Without a network now, the phone tries again when it has one.
      if (!done) await wake(DateTime.now(), item.id);
    }),
  );
  return true;
}

/// Above the field of a conversation or channel: what waits to leave there.
class ScheduledBar extends ConsumerWidget {
  const ScheduledBar(this.kind, this.target, {super.key});

  final ScheduledKind kind;

  /// Null for every status, whatever its group.
  final String? target;

  bool _here(ScheduledSend item) =>
      item.kind == kind && (target == null || item.target == target);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = (ref.watch(scheduledProvider).value ?? const []).where(_here);
    if (items.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.schedule_send),
        title: Text(l10n.scheduledCount(items.length)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          useRootNavigator: true,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (_) => _Waiting(_here),
        ),
      ),
    );
  }
}

class _Waiting extends ConsumerWidget {
  const _Waiting(this.here);

  final bool Function(ScheduledSend) here;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final items = (ref.watch(scheduledProvider).value ?? const [])
        .where(here)
        .toList();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: Spacing.m),
          children: [
            if (items.isEmpty) ListTile(title: Text(l10n.scheduledCount(0))),
            for (final item in items)
              ListTile(
                leading: Icon(
                  item.failed
                      ? Icons.error_outline
                      : item.everyDays > 0
                      ? Icons.repeat
                      : Icons.schedule,
                  color: item.failed ? scheme.error : null,
                ),
                title: Text(
                  item.text.isNotEmpty
                      ? item.text
                      : item.files.firstOrNull?['voice'] == true
                      ? l10n.voiceMessage
                      : item.files.length > 1
                      ? '${l10n.attachment} × ${item.files.length}'
                      : l10n.attachment,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  item.failed
                      ? l10n.scheduleNotSent
                      : '${scheduleWhen(context, item.nextFrom(DateTime.now()))}'
                            ' · ${scheduleRepeatName(l10n, item.everyDays)}'
                            '${item.handed ? '' : '\n${l10n.scheduleWaiting}'}',
                ),
                trailing: IconButton(
                  tooltip: l10n.delete,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final messaging = ref.read(chatsProvider).messaging;
                    // What the server holds is taken back there first.
                    if (item.handed && messaging != null) {
                      try {
                        await messaging.cancelScheduled(item.id);
                      } on Exception {
                        messenger.showSnackBar(
                          SnackBar(content: Text(l10n.scheduleCancelFailed)),
                        );
                        return;
                      }
                    }
                    await ref.read(scheduledStoreProvider)?.remove(item.id);
                    ref.invalidate(scheduledProvider);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
