import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Pulling a message to the right answers it. It follows the finger, shows the
/// arrow, and springs back once let go.
class SwipeToReply extends StatefulWidget {
  const SwipeToReply({required this.onReply, required this.child, super.key});

  /// Null where nothing can be answered.
  final VoidCallback? onReply;
  final Widget child;

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply>
    with SingleTickerProviderStateMixin {
  /// How far the finger must pull, and how far the message follows it.
  static const _enough = 56.0;
  static const _most = 76.0;

  late final _offset = AnimationController.unbounded(vsync: this);
  var _armed = false;

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails details) {
    _offset.value = (_offset.value + details.delta.dx).clamp(0, _most);
    final armed = _offset.value >= _enough;
    // A tap of the finger says it is enough: it can be let go.
    if (armed && !_armed) HapticFeedback.selectionClick();
    _armed = armed;
  }

  void _release() {
    if (_armed) widget.onReply?.call();
    _armed = false;
    _offset.animateTo(
      0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onReply == null) return widget.child;
    return GestureDetector(
      // The whole width of the line, not only the bubble.
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _drag,
      onHorizontalDragEnd: (_) => _release(),
      onHorizontalDragCancel: _release,
      child: AnimatedBuilder(
        animation: _offset,
        child: widget.child,
        builder: (context, child) {
          final pulled = max(0.0, _offset.value);
          return Stack(
            children: [
              if (pulled > 0)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Opacity(
                      opacity: min(1, pulled / _enough),
                      child: Icon(
                        Icons.reply,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              Transform.translate(offset: Offset(pulled, 0), child: child),
            ],
          );
        },
      ),
    );
  }
}
