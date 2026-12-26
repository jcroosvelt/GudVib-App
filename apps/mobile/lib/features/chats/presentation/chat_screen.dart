import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../l10n/app_localizations.dart';

/// A conversation in demo mode. Typed messages stay in memory and are lost
/// when the screen closes.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chat, this.isNew = false});

  final DemoChat chat;

  /// Opened from the contacts with no earlier message.
  final bool isNew;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final _messages = <DemoMessage>[if (!widget.isNew) ...Demo.messages];
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final time = TimeOfDay.now().format(context);
    setState(() => _messages.add(DemoMessage(text, time, mine: true)));
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chat = widget.chat;

    Widget action(IconData icon, String tooltip) => IconButton(
      tooltip: tooltip,
      color: scheme.primary,
      icon: Icon(icon, size: 28),
      onPressed: () => comingSoon(context),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        titleSpacing: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Avatar(chat.name, radius: 22, group: chat.group),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    chat.group
                        ? l10n.memberCount(chat.members)
                        : chat.online
                        ? l10n.online
                        : '',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          action(Icons.videocam_outlined, l10n.videoCall),
          action(Icons.call_outlined, l10n.audioCall),
          const SizedBox(width: Spacing.s),
        ],
      ),
      body: CustomPaint(
        painter: _Doodles(scheme.onSurface.withValues(alpha: 0.05)),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(14),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) =>
                      _Bubble(_messages[_messages.length - 1 - index]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: scheme.surfaceContainerLowest,
                        elevation: 1,
                        borderRadius: BorderRadius.circular(28),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: l10n.emoji,
                              icon: const Icon(Icons.sentiment_satisfied_alt),
                              onPressed: () => comingSoon(context),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _input,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => _send(),
                                minLines: 1,
                                maxLines: 4,
                                decoration: InputDecoration(
                                  hintText: l10n.writeMessage,
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.attach,
                              icon: const Icon(Icons.attach_file),
                              onPressed: () => comingSoon(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.s),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        fixedSize: const Size(52, 52),
                      ),
                      tooltip: l10n.send,
                      icon: const Icon(Icons.send),
                      onPressed: _send,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);

  final DemoMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = message.mine;
    final text = message.kind == MessageKind.text;
    final voice = message.kind == MessageKind.voice;
    final foreground = mine && text ? scheme.onPrimary : scheme.onSurface;

    Widget meta(Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message.time, style: TextStyle(color: color, fontSize: 11)),
        if (mine) ...[
          const SizedBox(width: 3),
          Icon(Icons.done_all, size: 15, color: color),
        ],
      ],
    );

    final Widget content = switch (message.kind) {
      MessageKind.text => Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 8,
        children: [
          Text(
            message.text,
            style: TextStyle(
              color: foreground,
              fontSize: 15,
              fontWeight: FontWeight.w500,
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

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: message.kind == MessageKind.photo
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(14, 9, 12, 7),
        decoration: BoxDecoration(
          color: voice
              ? scheme.surfaceContainerLowest
              : mine
              ? (text ? scheme.primary : null)
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(18),
        ),
        child: content,
      ),
    );
  }
}

/// Faint pattern behind the conversation.
class _Doodles extends CustomPainter {
  const _Doodles(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final random = math.Random(7);
    for (var y = 0.0; y < size.height; y += 34) {
      for (var x = 0.0; x < size.width; x += 34) {
        final at = Offset(x + random.nextDouble() * 14, y + random.nextInt(14));
        switch (random.nextInt(3)) {
          case 0:
            canvas.drawCircle(at, 5, paint);
          case 1:
            canvas.drawArc(
              Rect.fromCircle(center: at, radius: 8),
              random.nextDouble() * 6,
              3.4,
              false,
              paint,
            );
          default:
            canvas.drawLine(at, at + const Offset(8, -6), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Doodles oldDelegate) => oldDelegate.color != color;
}
