import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'admin_repository.dart';
import 'announcement_card.dart';

/// Those closed on this device since the application started.
class DismissedAnnouncements extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String id) => state = {...state, id};
}

final dismissedAnnouncementsProvider =
    NotifierProvider<DismissedAnnouncements, Set<String>>(
      DismissedAnnouncements.new,
    );

/// The newest message of the team not yet closed, above [child].
class AnnouncementsBanner extends ConsumerWidget {
  const AnnouncementsBanner({
    super.key,
    required this.child,
    this.visible = true,
  });

  final bool visible;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final closed = ref.watch(dismissedAnnouncementsProvider);
    final news = (ref.watch(announcementsProvider).value ?? const [])
        .where((a) => !closed.contains(a.text('id')))
        .firstOrNull;
    // Always the same shape, so that the tab below keeps its state.
    return Column(
      children: [
        if (visible && news != null)
          // Kept small, even with very large text: the tab needs the room.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.s,
                Spacing.s,
                Spacing.s,
                0,
              ),
              child: AnnouncementCard(
                brief: true,
                title: news.text('title'),
                text: news.text('text'),
                level: news.text('level'),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: AppLocalizations.of(context).adminDismiss,
                  onPressed: () => ref
                      .read(dismissedAnnouncementsProvider.notifier)
                      .add(news.text('id')),
                ),
              ),
            ),
          ),
        Expanded(child: child),
      ],
    );
  }
}
