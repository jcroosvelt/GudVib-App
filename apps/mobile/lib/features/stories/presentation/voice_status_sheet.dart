import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/status_style.dart';
import '../../../l10n/app_localizations.dart';
import '../../settings/preferences.dart';
import '../../chats/data/chat_models.dart';
import '../../chats/data/voice_recorder.dart';
import '../../scheduled/schedule_ui.dart';
import '../../scheduled/scheduled.dart';
import '../data/status_models.dart';

/// Records a status of one minute at most. Pops with the sound, the index of
/// the background chosen and, after a long press on publish, its hour.
class VoiceStatusSheet extends StatefulWidget {
  const VoiceStatusSheet({super.key});

  @override
  State<VoiceStatusSheet> createState() => _VoiceStatusSheetState();
}

class _VoiceStatusSheetState extends State<VoiceStatusSheet> {
  final _recorder = VoiceRecorder();
  Timer? _tick;
  Voice? _voice;
  var _recording = false;
  var _background = 0;

  @override
  void dispose() {
    _tick?.cancel();
    if (_recording) unawaited(_recorder.cancel());
    unawaited(_recorder.dispose());
    super.dispose();
  }

  Future<void> _start() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var started = false;
    try {
      final prefs = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(preferencesProvider);
      started = await _recorder.start(
        pauseMusic: prefs.pauseForRecording,
        microphone: prefs.microphone,
      );
    } on Exception {
      started = false;
    }
    if (!mounted) return;
    if (!started) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.microphoneRefused)));
      return;
    }
    setState(() {
      _recording = true;
      _voice = null;
    });
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_recorder.seconds >= maxStatusVoiceSeconds) {
        _stop();
      } else if (mounted) {
        setState(() {});
      }
    });
  }

  Future<void> _stop() async {
    _tick?.cancel();
    if (!_recording) return;
    _recording = false;
    final voice = await _recorder.stop();
    if (!mounted) return;
    setState(() {
      _voice = voice == null || voice.seconds <= maxStatusVoiceSeconds
          ? voice
          : Voice(voice.bytes, voice.mime, maxStatusVoiceSeconds);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final voice = _voice;
    final seconds = _recording ? _recorder.seconds : voice?.seconds ?? 0;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.voiceStatus,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: Spacing.s),
            Text(
              '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
              style: Theme.of(context).textTheme.displaySmall,
            ),
            Text(l10n.voiceStatusLimit),
            const SizedBox(height: Spacing.s),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final (i, color) in statusColors.indexed)
                  IconButton(
                    tooltip: '${i + 1}',
                    onPressed: () => setState(() => _background = i),
                    icon: CircleAvatar(
                      radius: 12,
                      backgroundColor: color,
                      child: i == _background
                          ? Icon(Icons.check, size: 16, color: inkOn([color]))
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.s),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                IconButton.filled(
                  iconSize: 32,
                  tooltip: _recording ? l10n.stopRecording : l10n.voiceMessage,
                  onPressed: _recording ? _stop : _start,
                  icon: Icon(_recording ? Icons.stop : Icons.mic),
                ),
                FilledButton(
                  onPressed: voice == null
                      ? null
                      : () => Navigator.pop(context, (
                          voice,
                          _background,
                          null as Schedule?,
                        )),
                  onLongPress: voice == null
                      ? null
                      : () async {
                          final schedule = await pickSchedule(context);
                          if (schedule == null || !context.mounted) return;
                          Navigator.pop(context, (
                            voice,
                            _background,
                            schedule as Schedule?,
                          ));
                        },
                  child: Text(l10n.publish),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
