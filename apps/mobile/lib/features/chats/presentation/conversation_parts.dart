import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../demo/demo_data.dart';
import '../../browser/link_card.dart';
import '../../browser/link_preview.dart';
import '../../browser/link_text.dart';

const bubbleStyles = 10;

/// The shape and the edge of a bubble, by style number.
BoxDecoration bubbleDecoration(
  int style, {
  required bool mine,
  required Color? fill,
  required Color edge,
}) {
  BorderRadius corners(double all, {double? tail}) {
    final r = Radius.circular(all);
    final t = Radius.circular(tail ?? all);
    return BorderRadius.only(
      topLeft: r,
      topRight: r,
      bottomLeft: mine ? r : t,
      bottomRight: mine ? t : r,
    );
  }

  final shadow = [
    const BoxShadow(
      color: Color(0x33000000),
      blurRadius: 6,
      offset: Offset(0, 3),
    ),
  ];
  return switch (style) {
    1 => BoxDecoration(color: fill, borderRadius: corners(18, tail: 3)),
    2 => BoxDecoration(color: fill, borderRadius: corners(30)),
    3 => BoxDecoration(color: fill, borderRadius: corners(5)),
    4 => BoxDecoration(
      color: fill,
      borderRadius: corners(18),
      boxShadow: shadow,
    ),
    5 => BoxDecoration(
      color: fill,
      borderRadius: corners(18),
      border: Border.all(color: edge, width: 1.5),
    ),
    6 => BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(mine ? 22 : 4),
        bottomRight: Radius.circular(mine ? 4 : 22),
        topRight: Radius.circular(mine ? 4 : 22),
        bottomLeft: Radius.circular(mine ? 22 : 4),
      ),
    ),
    7 => BoxDecoration(
      gradient: fill == null
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [fill, Color.lerp(fill, edge, 0.35)!],
            ),
      borderRadius: corners(18),
    ),
    8 => BoxDecoration(
      color: fill,
      borderRadius: corners(10, tail: 0),
      boxShadow: shadow,
    ),
    9 => BoxDecoration(
      color: fill,
      borderRadius: corners(24, tail: 8),
      border: Border.all(color: edge.withValues(alpha: 0.5), width: 3),
    ),
    _ => BoxDecoration(color: fill, borderRadius: corners(18)),
  };
}

class Bubble extends StatelessWidget {
  const Bubble(
    this.message, {
    super.key,
    this.received = true,
    this.quote,
    this.starred = false,
    this.color,
    this.child,
    this.textScale = 1,
    this.textColor,
    this.seen = false,
    this.edited,
    this.faded = false,
    this.preview,
    this.style = 0,
    this.reactions = '',
    this.author,
  });

  /// One of [bubbleStyles].
  final int style;

  /// What the first link leads to.
  final LinkPreview? preview;

  /// Who wrote it, in a group.
  final String? author;

  /// The other side has read it.
  final bool seen;

  /// Word shown beside the time of a corrected message.
  final String? edited;

  /// A message that was deleted: only its trace.
  final bool faded;

  final String reactions;

  /// Choices of the settings: size of the text, and its colour when received.
  final double textScale;
  final Color? textColor;

  /// Replaces the text, for a voice note.
  final Widget? child;

  /// Text of the message being answered.
  final String? quote;
  final bool starred;

  /// Colour of my messages in this conversation.
  final Color? color;

  /// Two ticks if the other side has it, one if it has only left.
  final bool received;

  final DemoMessage message;

  Widget _signed(ColorScheme scheme, Widget content) {
    final author = this.author;
    if (author == null) return content;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          author,
          style: TextStyle(
            color: scheme.primary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        content,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = message.mine;
    final text = message.kind == MessageKind.text;
    final voice = message.kind == MessageKind.voice;
    // A chosen colour is dark: it only applies to light received bubbles.
    final light = scheme.brightness == Brightness.light;
    final foreground = mine && text
        ? scheme.onPrimary
        : (!mine && light ? textColor : null) ?? scheme.onSurface;

    Widget meta(Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (starred) ...[
          Icon(Icons.star, size: 12, color: color),
          const SizedBox(width: 3),
        ],
        Text(
          edited == null ? message.time : '$edited ${message.time}',
          style: TextStyle(color: color, fontSize: 11),
        ),
        if (mine) ...[
          const SizedBox(width: 3),
          Icon(
            received || seen ? Icons.done_all : Icons.done,
            size: 15,
            color: seen ? const Color(0xFF53D8FB) : color,
          ),
        ],
      ],
    );

    final custom = child;
    final Widget content = custom != null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [custom, meta(foreground)],
          )
        : switch (message.kind) {
            MessageKind.text => Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 8,
              children: [
                if (preview != null) LinkCard(preview!),
                LinkText(
                  message.text,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 15 * textScale,
                    fontWeight: FontWeight.w500,
                    fontStyle: faded ? FontStyle.italic : null,
                  ),
                ),
                meta(mine ? foreground : scheme.onSurfaceVariant),
              ],
            ),
            MessageKind.photo => ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Image.asset(
                    'assets/demo/beach.jpg',
                    width: 250,
                    height: 140,
                    fit: BoxFit.cover,
                    semanticLabel: message.text,
                  ),
                  Positioned(right: 10, bottom: 6, child: meta(Colors.white)),
                ],
              ),
            ),
            MessageKind.voice => Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                      child: const Icon(Icons.play_arrow),
                    ),
                    const SizedBox(width: Spacing.s),
                    for (var i = 0; i < 28; i++)
                      Container(
                        width: 2.5,
                        height: 6 + 18 * math.sin(i * 1.7).abs(),
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        color: scheme.primary,
                      ),
                    const SizedBox(width: Spacing.s),
                    Text(message.text, style: const TextStyle(fontSize: 12)),
                  ],
                ),
                meta(scheme.primary),
              ],
            ),
          };

    final quote = this.quote;
    final bubble = Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: message.kind == MessageKind.photo
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(14, 9, 12, 7),
        decoration: bubbleDecoration(
          style,
          mine: mine,
          edge: scheme.outline,
          fill: voice
              ? scheme.surfaceContainerLowest
              : mine
              ? (text ? color ?? scheme.primary : null)
              : scheme.surfaceContainerHigh,
        ),
        child: _signed(
          scheme,
          quote == null
              ? content
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.only(left: 8),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: foreground, width: 3),
                        ),
                      ),
                      child: Text(
                        quote,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: foreground, fontSize: 13),
                      ),
                    ),
                    content,
                  ],
                ),
        ),
      ),
    );
    if (reactions.isEmpty) return bubble;
    return Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        bubble,
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(reactions, style: const TextStyle(fontSize: 14)),
        ),
      ],
    );
  }
}
