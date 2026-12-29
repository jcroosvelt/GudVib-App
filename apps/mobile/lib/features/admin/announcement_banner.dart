// The operator's word to everyone, at the top of the conversations until it is
// closed.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../official/official.dart';
import 'admin_repository.dart';

/// Those already closed on this device.
final closedAnnouncementsProvider =
    AsyncNotifierProvider<LocalIds, Set<String>>(
      () => LocalIds('closed_announcements'),
    );

class AnnouncementBanner extends ConsumerWidget {
  const AnnouncementBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closed = ref.watch(closedAnnouncementsProvider).value;
    final announcement = closed == null
        ? null
        : ref
              .watch(announcementsProvider)
              .value
              ?.where((a) => !closed.contains(a.id))
              .firstOrNull;
    if (announcement == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 2, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.campaign_outlined, color: scheme.primary),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  announcement.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(announcement.body),
              ],
            ),
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).close,
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => ref
                .read(closedAnnouncementsProvider.notifier)
                .add(announcement.id),
          ),
        ],
      ),
    );
  }
}
