import 'bubble_shapes.dart';
export 'bubble_shapes.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/theme/name_colors.dart';
import '../../../demo/demo_data.dart';
import '../data/chat_models.dart';
import '../../../l10n/app_localizations.dart';
import '../../browser/link_card.dart';
import '../../browser/link_preview.dart';
import '../../browser/link_text.dart';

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
    this.waiting = false,
    this.failed = false,
    this.edited,
    this.faded = false,
    this.preview,
    this.style = 0,
    this.corners = 18,
    this.reactions = '',
    this.author,
    this.authorColor = 0,
    this.plain = false,
    this.views,
    this.forwarded = false,
  });

  /// Passed on from elsewhere: said above it.
  final bool forwarded;

  /// A light bubble whoever wrote it: for a card, read like a page.
  final bool plain;

  /// How many saw it, under a message of a group or of a broadcast.
  final int? views;

  /// One of [bubbleStyles].
  final int style;
  final double corners;

  /// What the first link leads to.
  final LinkPreview? preview;

  /// Who wrote it, in a group.
  final String? author;
  final int authorColor;

  /// The other side has read it.
  final bool seen;

  /// Not sent yet: there was no network.
  final bool waiting;

  /// It can no longer be sent.
  final bool failed;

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

  Widget _signed(Color colour, Widget content) {
    final author = this.author;
    if (author == null) return content;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          author,
          style: TextStyle(
            color: colour,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        content,
      ],
    );
  }

  Widget _passedOn(BuildContext context, Color colour, Widget content) {
    if (!forwarded) return content;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.flip(
              flipX: true,
              child: Icon(Icons.reply, size: 14, color: colour),
            ),
            const SizedBox(width: 4),
            Text(
              AppLocalizations.of(context).forwardedMark,
              style: TextStyle(
                color: colour,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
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
    final foreground = mine && text && !plain
        ? scheme.onPrimary
        : (!mine && light ? textColor : null) ?? scheme.onSurface;

    Widget meta(Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (starred) ...[
          Icon(Icons.star, size: 12, color: color),
          const SizedBox(width: 3),
        ],
        if (views case final views?) ...[
          Icon(Icons.visibility_outlined, size: 12, color: color),
          const SizedBox(width: 2),
          Text('$views', style: TextStyle(color: color, fontSize: 11)),
          const SizedBox(width: 6),
        ],
        Text(
          edited == null ? message.time : '$edited ${message.time}',
          style: TextStyle(color: color, fontSize: 11),
        ),
        if (mine) ...[
          const SizedBox(width: 3),
          Icon(
            failed
                ? Icons.error_outline
                : waiting
                ? Icons.schedule
                : received || seen
                ? Icons.done_all
                : Icons.done,
            size: waiting || failed ? 13 : 15,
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
        margin: const EdgeInsets.symmetric(vertical: 8),
        clipBehavior: message.kind == MessageKind.photo
            ? Clip.antiAlias
            : Clip.none,
        padding: message.kind == MessageKind.photo
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(14, 9, 12, 7) + bubbleInsets(style),
        decoration: bubbleDecoration(
          style,
          corners: corners,
          mine: mine,
          edge: scheme.outline,
          fill: voice || plain
              ? scheme.surfaceContainerLowest
              : mine
              ? (text ? color ?? scheme.primary : null)
              : scheme.surfaceContainerHigh,
        ),
        child: _signed(
          nameColor(context, authorColor),
          _passedOn(
            context,
            voice || plain || !mine ? scheme.onSurfaceVariant : foreground,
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

/// A voice note in words, for a quote or a list. Its own text starts with an
/// emoji, after which some phones draw the digits in the emoji font. Null for
/// anything else.
String? voiceLine(AppLocalizations l10n, ChatMessage message) {
  final seconds = message.voiceSeconds;
  if (seconds == null) return null;
  return '${l10n.voiceMessage} · ${seconds ~/ 60}:'
      '${(seconds % 60).toString().padLeft(2, '0')}';
}
