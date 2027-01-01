import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

const quickReactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// The reactions floating over the message held down.
class ReactionBar extends StatelessWidget {
  const ReactionBar({
    required this.mine,
    required this.onReact,
    required this.onMore,
    super.key,
  });

  /// My reaction to it, to show and to take back.
  final String? mine;
  final ValueChanged<String> onReact;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.7, end: 1.0),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Material(
        color: scheme.surfaceContainerLowest,
        elevation: 4,
        borderRadius: BorderRadius.circular(40),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final emoji in quickReactions)
                  IconButton(
                    isSelected: mine == emoji,
                    onPressed: () => onReact(emoji),
                    icon: Text(
                      emoji,
                      style: const TextStyle(
                        fontSize: 30,
                        fontFamilyFallback: ['GudEmoji', 'NotoColorEmoji'],
                      ),
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: mine == emoji
                          ? scheme.surfaceContainerHighest
                          : null,
                    ),
                  ),
                IconButton(
                  tooltip: l10n.emojiMore,
                  onPressed: onMore,
                  icon: const Icon(Icons.add),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHigh,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
