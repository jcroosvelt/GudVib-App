import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// One line that slides along when it does not fit, so it can be read whole:
/// a pause, one full turn, and again.
class MovingText extends StatelessWidget {
  const MovingText(this.text, {this.style, super.key});

  final String text;
  final TextStyle? style;

  static const _gap = 48.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      // Still for those who asked for no animation.
      if (width <= box.maxWidth || MediaQuery.disableAnimationsOf(context)) {
        return Text(
          text,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      }
      return _Sliding(
        key: ValueKey(text),
        text: text,
        style: style,
        turn: width + _gap,
      );
    },
  );
}

class _Sliding extends StatefulWidget {
  const _Sliding({
    required this.text,
    required this.turn,
    this.style,
    super.key,
  });

  final String text;
  final TextStyle? style;

  /// How far it goes before it is back where it began.
  final double turn;

  @override
  State<_Sliding> createState() => _SlidingState();
}

class _SlidingState extends State<_Sliding> {
  /// Points a second.
  static const _speed = 32.0;

  final _scroll = ScrollController();
  Timer? _pause;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void dispose() {
    _pause?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _wait() => _pause = Timer(const Duration(milliseconds: 1500), _go);

  Future<void> _go() async {
    if (!mounted || !_scroll.hasClients) return;
    await _scroll.animateTo(
      widget.turn,
      duration: Duration(milliseconds: (widget.turn / _speed * 1000).round()),
      curve: Curves.linear,
    );
    if (!mounted || !_scroll.hasClients) return;
    // The second copy is now where the first one started.
    _scroll.jumpTo(0);
    _wait();
  }

  @override
  Widget build(BuildContext context) {
    final line = Text(widget.text, style: widget.style, maxLines: 1);
    return Semantics(
      label: widget.text,
      child: ExcludeSemantics(
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(
            children: [
              line,
              const SizedBox(width: MovingText._gap),
              line,
              // Room to bring the second copy all the way to the left.
              const SizedBox(width: 400),
            ],
          ),
        ),
      ),
    );
  }
}
