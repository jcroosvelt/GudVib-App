import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/story_strip.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../../preview/preview_screens.dart';

class StoriesScreen extends ConsumerWidget {
  const StoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(demoModeProvider)) {
      return EmptyState(
        icon: Icons.play_circle_outline,
        title: l10n.storiesEmptyTitle,
        body: l10n.storiesEmptyBody,
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      children: [
        const StoryStrip(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      openPreview(context, const StoryComposerPreview()),
                  icon: const Icon(Icons.add),
                  label: const Text('Statut'),
                ),
              ),
              const SizedBox(width: Spacing.s),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => openPreview(context, const LivePreview()),
                  icon: const Icon(Icons.sensors),
                  label: const Text('Direct'),
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(Spacing.m, Spacing.m, Spacing.m, 4),
          child: Text(
            'Directs',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        for (final (name, title, viewers, video) in const [
          ('Jean Baptiste', 'Coucher de soleil', 128, true),
          ('Sophia Joseph', 'On discute', 34, false),
        ])
          ListTile(
            leading: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD92D3A), width: 2.5),
              ),
              child: Avatar(name),
            ),
            title: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text('$title · $viewers en ligne'),
            trailing: Badge(
              backgroundColor: const Color(0xFFD92D3A),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              largeSize: 22,
              label: Text(video ? 'VIDÉO' : 'AUDIO'),
            ),
            onTap: () => comingSoon(context),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, Spacing.s, 14, 0),
          child: SizedBox(
            height: 420,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: const _SampleStatus(),
            ),
          ),
        ),
      ],
    );
  }
}

class _SampleStatus extends StatelessWidget {
  const _SampleStatus();

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/demo/sunset.jpg',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
        Positioned(
          left: 12,
          top: 12,
          right: 4,
          child: Row(
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: EdgeInsets.all(2),
                  child: Avatar('Marie Dérilus', radius: 22),
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Marie Dérilus\n',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: 'il y a 45 min',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  style: white,
                ),
              ),
              IconButton(
                tooltip: AppLocalizations.of(context).more,
                color: Colors.white,
                icon: const Icon(Icons.more_horiz),
                onPressed: () => comingSoon(context),
              ),
            ],
          ),
        ),
        Center(
          child: Transform.rotate(
            angle: -0.17,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Bonne soirée !',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Caveat',
                    fontSize: 50,
                  ),
                ),
                SizedBox(height: Spacing.s),
                Icon(Icons.favorite_border, color: Colors.white, size: 52),
              ],
            ),
          ),
        ),
        const Positioned(
          left: Spacing.m,
          bottom: Spacing.m,
          child: Row(
            children: [
              Icon(Icons.visibility_outlined, color: Colors.white, size: 22),
              SizedBox(width: 6),
              Text('45', style: white),
            ],
          ),
        ),
      ],
    );
  }
}
