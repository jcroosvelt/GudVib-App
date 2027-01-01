import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device/proximity.dart';
import '../../settings/preferences.dart';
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
    required this.goneLabel,
    this.onProgress,
  });

  /// How much has played, from 0 to 1.
  final ValueChanged<double>? onProgress;

  final Future<Voice?> Function() load;
  final String label;
  final Color color;
  final String playLabel;
  final String pauseLabel;
  final String goneLabel;

  /// Notes being played: the ear is then for listening, not for talking.
  static var playing = 0;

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
  StreamSubscription<bool>? _ear;
  var _atEar = false;
  var _pausesMusic = true;

  /// Where the sound goes: the earpiece at the ear, the speaker otherwise.
  Future<void> _route(AudioPlayer player) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await player.setAudioContext(
      AudioContext(
        android: AudioContextAndroid(
          audioMode: _atEar
              ? AndroidAudioMode.inCommunication
              : AndroidAudioMode.normal,
          usageType: _atEar
              ? AndroidUsageType.voiceCommunication
              : AndroidUsageType.media,
          contentType: AndroidContentType.speech,
          audioFocus: _pausesMusic
              ? AndroidAudioFocus.gainTransient
              : AndroidAudioFocus.none,
        ),
      ),
    );
  }

  Future<void> _moved(bool near) async {
    final player = _player;
    if (player == null || near == _atEar || !_playing) return;
    _atEar = near;
    final at = _position;
    await _route(player);
    // Changing the route starts the note over.
    await player.seek(at);
  }

  /// Stops watching the ear and gives the speaker back.
  void _rest() {
    if (_playing) VoicePlayer.playing--;
    _playing = false;
    _ear?.cancel();
    _ear = null;
    if (_atEar && _player != null) {
      _atEar = false;
      unawaited(_route(_player!));
    }
  }

  @override
  void dispose() {
    _rest();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player?.pause();
      setState(_rest);
      return;
    }
    Voice? voice;
    try {
      voice = await widget.load();
    } on Exception {
      voice = null;
    }
    if (!mounted) return;
    if (voice == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(widget.goneLabel)));
      return;
    }
    _seconds = voice.seconds;
    var player = _player;
    if (player == null) {
      player = _player = AudioPlayer();
      _subscriptions
        ..add(
          player.onPositionChanged.listen((at) {
            setState(() => _position = at);
            if (_seconds > 0) {
              widget.onProgress?.call(
                (at.inMilliseconds / (_seconds * 1000)).clamp(0.0, 1.0),
              );
            }
          }),
        )
        ..add(
          player.onPlayerComplete.listen(
            (_) => setState(() {
              _rest();
              _position = Duration.zero;
            }),
          ),
        );
    }
    final prefs = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(preferencesProvider);
    _pausesMusic = prefs.pauseForVoice;
    await _route(player);
    if (!mounted) return;
    setState(() => _playing = true);
    VoicePlayer.playing++;
    if (prefs.raiseToListen) _ear = proximity().listen(_moved);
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
