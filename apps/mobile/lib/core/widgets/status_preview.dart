import 'package:material_ui/material_ui.dart';

import '../../features/media/data/media_models.dart';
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
  StatusPreview(StatusPost post, {super.key, this.radius = 28, bool? unseen})
    : text = post.text,
      background = post.background,
      font = post.font,
      media = post.media,
      voice = post.voiceSeconds != null,
      unseen = unseen ?? !post.seen;

  /// A status published by an account, a channel or a group.
  const StatusPreview.published({
    required this.text,
    required this.background,
    required this.font,
    required this.media,
    required this.unseen,
    this.radius = 28,
    super.key,
  }) : voice = false;

  final String text;
  final int background;
  final int font;
  final MediaRef? media;
  final bool voice;
  final double radius;

  final bool unseen;

  @override
  Widget build(BuildContext context) {
    final colors = statusColorsAt(background);
    final ink = inkOn(colors);
    final thumb = media?.thumbBytes;
    final video = media?.video ?? false;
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
      final icon = voice
          ? Icons.mic
          : media != null
          ? (video ? Icons.videocam : Icons.photo)
          : null;
      content = StatusBackdrop(
        colors,
        child: Center(
          child: icon != null
              ? Icon(icon, color: ink, size: radius)
              : Padding(
                  padding: const EdgeInsets.all(5),
                  child: Text(
                    text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily:
                          statusFonts[font < statusFonts.length ? font : 0].$2,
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
            color: unseen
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
