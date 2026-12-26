import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chat_models.dart';

/// Play button and progress of a voice note, inside its bubble.
class VoicePlayer extends StatefulWidget {
  const VoicePlayer({
    super.key,
    required this.load,
    required this.label,
    required this.color,
    required this.playLabel,
    required this.pauseLabel,
  });

  final Future<Voice?> Function() load;
  final String label;
  final Color color;
  final String playLabel;
  final String pauseLabel;

  @override
  State<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<VoicePlayer> {
  // Created on first use: nothing is opened for notes nobody plays.
  AudioPlayer? _player;
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _playing = false;
  var _position = Duration.zero;
  var _seconds = 0;

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player?.pause();
      setState(() => _playing = false);
      return;
    }
    final voice = await widget.load();
    if (voice == null || !mounted) return;
    _seconds = voice.seconds;
    var player = _player;
    if (player == null) {
      player = _player = AudioPlayer();
      _subscriptions
        ..add(
          player.onPositionChanged.listen(
            (at) => setState(() => _position = at),
          ),
        )
        ..add(
          player.onPlayerComplete.listen(
            (_) => setState(() {
              _playing = false;
              _position = Duration.zero;
            }),
          ),
        );
    }
    setState(() => _playing = true);
    _position == Duration.zero
        ? await player.play(
            BytesSource(Uint8List.fromList(voice.bytes), mimeType: voice.mime),
          )
        : await player.resume();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _seconds == 0
        ? 0.0
        : (_position.inMilliseconds / (_seconds * 1000)).clamp(0.0, 1.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: _playing ? widget.pauseLabel : widget.playLabel,
          color: widget.color,
          icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
          onPressed: _toggle,
        ),
        SizedBox(
          width: 110,
          child: LinearProgressIndicator(
            value: progress,
            color: widget.color,
            backgroundColor: widget.color.withValues(alpha: 0.25),
          ),
        ),
        const SizedBox(width: 8),
        Text(widget.label, style: TextStyle(color: widget.color, fontSize: 12)),
      ],
    );
  }
}
