import 'package:material_ui/material_ui.dart';

import '../../features/stories/data/status_models.dart';
import 'status_style.dart';

List<Color> statusColorsAt(int index) {
  if (index < statusColors.length) return [statusColors[index]];
  final gradient = index - statusColors.length;
  return statusGradients[gradient < statusGradients.length ? gradient : 0];
}

/// A status in a circle, as it looks: its text on its colours, or the small
/// picture of its photo or video.
class StatusPreview extends StatelessWidget {
  const StatusPreview(this.post, {super.key, this.radius = 28, this.unseen});

  final StatusPost post;
  final double radius;

  /// Null asks the post itself.
  final bool? unseen;

  @override
  Widget build(BuildContext context) {
    final fresh = unseen ?? !post.seen;
    final colors = statusColorsAt(post.background);
    final ink = inkOn(colors);
    final thumb = post.media?.thumbBytes;
    final video = post.media?.video ?? false;
    final Widget content;
    if (thumb != null) {
      content = Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(thumb, fit: BoxFit.cover, gaplessPlayback: true),
          if (video)
            Icon(Icons.play_circle_fill, color: Colors.white, size: radius),
        ],
      );
    } else {
      final icon = post.voiceSeconds != null
          ? Icons.mic
          : post.media != null
          ? (video ? Icons.videocam : Icons.photo)
          : null;
      content = DecoratedBox(
        decoration: statusBackground(colors),
        child: Center(
          child: icon != null
              ? Icon(icon, color: ink, size: radius)
              : Padding(
                  padding: const EdgeInsets.all(5),
                  child: Text(
                    post.text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily:
                          statusFonts[post.font < statusFonts.length
                                  ? post.font
                                  : 0]
                              .$2,
                      color: ink,
                      fontSize: radius * 0.3,
                      height: 1.15,
                    ),
                  ),
                ),
        ),
      );
    }
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            width: 2.5,
            color: fresh
                ? const Color(0xFF12B5D6)
                : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: ClipOval(
          child: SizedBox.square(dimension: radius * 2, child: content),
        ),
      ),
    );
  }
}
