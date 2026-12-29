// What a broadcast looks like, for whoever leads it and whoever watches. It
// only draws: the media server is the business of the screen around it.
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/avatar.dart';
import '../../../l10n/app_localizations.dart';

const liveRed = Color(0xFFE5364B);
const liveBack = [Color(0xFF101A45), Color(0xFF0B45E6)];

class LiveComment {
  const LiveComment(this.name, this.text);

  final String name;
  final String text;

  static const maxLength = 200;
}

/// How many may come up beside the host.
const liveMaxGuests = 3;

/// Someone on stage beside the host.
class LiveGuest {
  const LiveGuest({
    required this.name,
    this.avatar,
    this.picture,
    this.mic = true,
    this.onRemove,
  });

  final String name;

  /// Shown when they only speak.
  final Widget? avatar;

  /// Their video; null when they only speak.
  final Widget? picture;
  final bool mic;

  /// Set for the host, who may take them off.
  final VoidCallback? onRemove;
}

/// Someone asking the host to come up.
class LiveAsk {
  const LiveAsk({
    required this.name,
    required this.video,
    required this.onAccept,
    required this.onRefuse,
  });

  final String name;
  final bool video;

  /// Null when the stage is full.
  final VoidCallback? onAccept;
  final VoidCallback onRefuse;
}

/// Where a viewer stands.
enum LiveStand { watching, asking, onStage }

/// "EN DIRECT", in red.
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: liveRed,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      AppLocalizations.of(context).liveBadge,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: .4,
      ),
    ),
  );
}

class LiveStage extends StatefulWidget {
  const LiveStage({
    super.key,
    required this.name,
    required this.avatar,
    required this.viewers,
    required this.comments,
    required this.hearts,
    required this.onComment,
    required this.onHeart,
    required this.onClose,
    this.title = '',
    this.picture,
    this.notice,
    this.hosting = false,
    this.mic = true,
    this.camera = true,
    this.onMic,
    this.onCamera,
    this.onFlip,
    this.guests = const [],
    this.asks = const [],
    this.stand = LiveStand.watching,
    this.onAsk,
    this.onCancelAsk,
    this.onStepDown,
  });

  /// Who broadcasts, and their picture.
  final String name;
  final Widget avatar;
  final String title;

  /// The video; null for sound only, or with the camera off.
  final Widget? picture;

  /// Something to know: connecting, interrupted, over.
  final String? notice;
  final int viewers;
  final List<LiveComment> comments;

  /// Hearts received so far.
  final int hearts;

  final bool hosting;
  final bool mic;
  final bool camera;

  /// Null before the room is joined.
  final ValueChanged<String>? onComment;
  final VoidCallback? onHeart;
  final VoidCallback onClose;

  /// The controls of whoever is on stage: the host, or a guest.
  final VoidCallback? onMic;
  final VoidCallback? onCamera;
  final VoidCallback? onFlip;

  final List<LiveGuest> guests;

  /// Those waiting for the host's answer.
  final List<LiveAsk> asks;

  /// For a viewer.
  final LiveStand stand;
  final VoidCallback? onAsk;
  final VoidCallback? onCancelAsk;
  final VoidCallback? onStepDown;

  @override
  State<LiveStage> createState() => _LiveStageState();
}

class _LiveStageState extends State<LiveStage> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty || widget.onComment == null) return;
    widget.onComment!(text);
    _input.clear();
  }

  Widget _pill(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0x59000000),
      borderRadius: BorderRadius.circular(8),
    ),
    child: child,
  );

  Widget _round(IconData icon, String label, VoidCallback? onPressed) =>
      IconButton.filled(
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0x66000000),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0x33000000),
          disabledForegroundColor: Colors.white38,
          minimumSize: const Size.square(48),
        ),
        onPressed: onPressed,
        icon: Icon(icon),
      );

  Widget _top(AppLocalizations l10n) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      widget.avatar,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 5,
          children: [
            Text(
              widget.title.isEmpty
                  ? widget.name
                  : '${widget.name} · ${widget.title}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                shadows: [Shadow(blurRadius: 6)],
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                const LiveBadge(),
                Semantics(
                  label: l10n.liveViewers(widget.viewers),
                  excludeSemantics: true,
                  child: _pill(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        const Icon(
                          Icons.visibility_outlined,
                          color: Colors.white,
                          size: 14,
                        ),
                        Text(
                          '${widget.viewers}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      _round(
        Icons.close,
        widget.hosting ? l10n.liveEndAction : l10n.liveLeave,
        widget.onClose,
      ),
    ],
  );

  Widget _tile(AppLocalizations l10n, LiveGuest guest) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      width: 94,
      height: 126,
      child: Stack(
        fit: StackFit.expand,
        children: [
          guest.picture ??
              DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: liveBack,
                  ),
                ),
                child: Center(
                  child: guest.avatar ?? Avatar(guest.name, radius: 24),
                ),
              ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ColoredBox(
              color: const Color(0x73000000),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Row(
                  spacing: 3,
                  children: [
                    if (!guest.mic)
                      const Icon(Icons.mic_off, size: 13, color: Colors.white),
                    Expanded(
                      child: Text(
                        guest.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (guest.onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: l10n.liveRemoveGuest(guest.name),
                iconSize: 18,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0x80000000),
                  foregroundColor: Colors.white,
                ),
                onPressed: guest.onRemove,
                icon: const Icon(Icons.close),
              ),
            ),
        ],
      ),
    ),
  );

  /// The oldest request, and how many wait behind it.
  Widget _question(AppLocalizations l10n, LiveAsk ask) => Container(
    padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
    decoration: BoxDecoration(
      color: const Color(0xD9101A45),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Icon(
              ask.video ? Icons.videocam : Icons.mic,
              color: Colors.white,
              size: 18,
            ),
            Expanded(
              child: Text(
                ask.video
                    ? l10n.liveWants(ask.name)
                    : l10n.liveWantsVoice(ask.name),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (widget.asks.length > 1)
              Text(
                '+${widget.asks.length - 1}',
                style: const TextStyle(color: Colors.white70),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: ask.onRefuse,
              child: Text(l10n.requestRefuse),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: liveRed,
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
              ),
              onPressed: ask.onAccept,
              child: Text(
                ask.onAccept == null ? l10n.liveStageFull : l10n.requestAccept,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _comments() => ShaderMask(
    // Older lines fade out above.
    shaderCallback: (rect) => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.transparent, Colors.white],
      stops: [0, .35],
    ).createShader(rect),
    blendMode: BlendMode.dstIn,
    child: ListView(
      reverse: true,
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      children: [
        for (final comment in widget.comments.reversed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${comment.name}  ',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(text: comment.text),
                ],
              ),
              style: const TextStyle(
                color: Colors.white,
                shadows: [Shadow(blurRadius: 6)],
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: liveBack.first,
      body: Stack(
        fit: StackFit.expand,
        children: [
          widget.picture ??
              DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: liveBack,
                  ),
                ),
                child: Align(
                  alignment: const Alignment(0, -.3),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 16,
                    children: [
                      Transform.scale(scale: 2.4, child: widget.avatar),
                      const SizedBox(height: 24),
                      Icon(
                        widget.mic ? Icons.graphic_eq : Icons.mic_off,
                        color: Colors.white70,
                        size: 36,
                      ),
                    ],
                  ),
                ),
              ),
          // Keeps what is written over the video readable.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x80000000),
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xB3000000),
                  ],
                  stops: [0, .2, .55, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _top(l10n),
                  if (widget.notice != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Center(
                        child: _pill(
                          Text(
                            widget.notice!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  if (widget.guests.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final guest in widget.guests) _tile(l10n, guest),
                        ],
                      ),
                    ),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 220),
                              child: _comments(),
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          spacing: 8,
                          children: [
                            Expanded(child: _Hearts(widget.hearts)),
                            if (widget.hosting ||
                                widget.stand == LiveStand.onStage) ...[
                              _round(
                                widget.mic ? Icons.mic : Icons.mic_off,
                                widget.mic ? l10n.muteMic : l10n.unmuteMic,
                                widget.onMic,
                              ),
                              if (widget.onCamera != null)
                                _round(
                                  widget.camera
                                      ? Icons.videocam
                                      : Icons.videocam_off,
                                  widget.camera
                                      ? l10n.cameraOff
                                      : l10n.cameraOn,
                                  widget.onCamera,
                                ),
                              if (widget.onFlip != null)
                                _round(
                                  Icons.cameraswitch,
                                  l10n.switchCamera,
                                  widget.onFlip,
                                ),
                            ],
                            if (!widget.hosting)
                              switch (widget.stand) {
                                LiveStand.watching => _round(
                                  Icons.back_hand_outlined,
                                  l10n.liveAsk,
                                  widget.onAsk,
                                ),
                                LiveStand.asking => _round(
                                  Icons.hourglass_top,
                                  l10n.liveAskCancel,
                                  widget.onCancelAsk,
                                ),
                                LiveStand.onStage => _round(
                                  Icons.logout,
                                  l10n.liveStepDown,
                                  widget.onStepDown,
                                ),
                              },
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (widget.asks.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _question(l10n, widget.asks.first),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          enabled: widget.onComment != null,
                          maxLength: LiveComment.maxLength,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          style: const TextStyle(color: Colors.white),
                          cursorColor: Colors.white,
                          decoration: InputDecoration(
                            counterText: '',
                            isDense: true,
                            filled: true,
                            fillColor: const Color(0x4DFFFFFF),
                            hintText: l10n.liveCommentHint,
                            hintStyle: const TextStyle(color: Colors.white70),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 13,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: IconButton(
                              tooltip: l10n.liveSend,
                              color: Colors.white,
                              icon: const Icon(Icons.send),
                              onPressed: widget.onComment == null
                                  ? null
                                  : _send,
                            ),
                          ),
                        ),
                      ),
                      _round(Icons.favorite, l10n.liveHeart, widget.onHeart),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The last hearts, rising and fading.
class _Hearts extends StatelessWidget {
  const _Hearts(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 48,
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            for (var n = count > 6 ? count - 6 : 0; n < count; n++)
              TweenAnimationBuilder<double>(
                key: ValueKey(n),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1600),
                curve: Curves.easeOut,
                builder: (context, t, child) => Positioned(
                  bottom: t * (box.maxHeight - 28).clamp(0, 260),
                  left: 8 + (n % 3) * 7,
                  child: Opacity(opacity: 1 - t, child: child),
                ),
                child: const Icon(Icons.favorite, color: liveRed, size: 26),
              ),
          ],
        ),
      ),
    ),
  );
}
