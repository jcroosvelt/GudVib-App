import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import 'admin_repository.dart';

typedef Tone = ({String emoji, String label, Color color});

const Map<String, Tone> announcementTones = {
  'info': (emoji: '📢', label: 'Info', color: Color(0xFF0B31B8)),
  'party': (emoji: '🎉', label: 'Fête', color: Color(0xFF7B2FF7)),
  'alert': (emoji: '⚠️', label: 'Alerte', color: Color(0xFFB3261E)),
};

const _hiddenKey = 'gudvib.hidden_announcements';

/// The news of the team that this device has not hidden, the newest first.
final announcementsProvider = FutureProvider<List<Json>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  if (repository == null || ref.watch(authProvider) is! SignedIn) {
    return const [];
  }
  try {
    final hidden = await _hidden(ref);
    return [
      for (final news in await repository.list('announcements'))
        if (!hidden.contains(news['id'])) news,
    ];
  } on Exception {
    // News can wait: nothing is shown, and the next start asks again.
    return const [];
  }
});

Future<List<String>> _hidden(Ref ref) async {
  final kept = await ref.read(accountStoreProvider).read(_hiddenKey);
  if (kept == null) return [];
  return (jsonDecode(kept) as List).cast<String>();
}

final _hideProvider = Provider(
  (ref) => (String id) async {
    final hidden = [...await _hidden(ref), id];
    await ref
        .read(accountStoreProvider)
        .write(
          _hiddenKey,
          // Old ones have expired: no need to remember them all.
          jsonEncode(hidden.sublist(hidden.length > 50 ? 1 : 0)),
        );
    ref.invalidate(announcementsProvider);
  },
);

/// Shown above the tabs. Asked again when the app comes back to the front.
class AnnouncementBanner extends ConsumerStatefulWidget {
  const AnnouncementBanner({super.key});

  @override
  ConsumerState<AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends ConsumerState<AnnouncementBanner> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(announcementsProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final news = ref.watch(announcementsProvider).value;
    if (news == null || news.isEmpty) return const SizedBox.shrink();
    final first = news.first;
    final tone = announcementTones[first['tone']] ?? announcementTones['info']!;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(Spacing.s, Spacing.s, Spacing.s, 0),
        padding: const EdgeInsets.only(left: Spacing.m),
        decoration: BoxDecoration(
          color: tone.color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Text(tone.emoji, style: const TextStyle(fontSize: 22)),
            ),
            const SizedBox(width: Spacing.s),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.s),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 120),
                  child: SingleChildScrollView(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${first['title']}\n',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          TextSpan(text: '${first['text']}'),
                        ],
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: AppLocalizations.of(context).dismissAnnouncement,
              color: Colors.white,
              icon: const Icon(Icons.close),
              onPressed: () => ref.read(_hideProvider)('${first['id']}'),
            ),
          ],
        ),
      ),
    );
  }
}
