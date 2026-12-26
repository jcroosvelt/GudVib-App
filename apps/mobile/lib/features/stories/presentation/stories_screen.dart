import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/story_strip.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';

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
    return Column(
      children: [
        const DemoBanner(),
        const StoryStrip(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Spacing.l),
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
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A2350), Color(0xFF9A3B22), Color(0xFF143A52)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: Spacing.m,
            top: Spacing.m,
            child: Row(
              children: [
                Avatar('Marie Dérilus', radius: 20),
                SizedBox(width: Spacing.s),
                Text('Marie Dérilus\nil y a 2 h', style: white),
              ],
            ),
          ),
          Center(
            child: Text(
              'Bonne soirée !\n♡',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Positioned(
            left: Spacing.m,
            bottom: Spacing.m,
            child: Row(
              children: [
                Icon(Icons.visibility, color: Colors.white, size: 18),
                SizedBox(width: 6),
                Text('45', style: white),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
