import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:material_ui/material_ui.dart';

import '../../notifications/data/phone_notices.dart';
import '../../../core/network/connection.dart';
import '../data/room_options.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/chats_controller.dart';
import '../data/call_tone.dart';
import '../../settings/preferences.dart';
import '../data/calls_repository.dart';

const _back = Color(0xFF101426);

/// A call may show over the locked phone; nothing else of the application may.
void _leaveLock() {
  if (kIsWeb) return;
  const MethodChannel('gudvib/screen')
      .invokeMethod<void>('overLock', false)
      .catchError((Object _) {});
}

/// Only one call screen at a time on a device.
bool _busy = false;

/// Starts calling the other person of a direct chat.
Future<void> startCall(
  BuildContext context,
  String chatId, {
  required bool video,
}) async {
  if (_busy) return;
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => CallScreen(chatId: chatId, video: video),
    ),
  );
}

/// Shows the ringing screen, if the call still rings and none is open.
Future<void> ringIncoming(
  WidgetRef ref,
  GoRouter router,
  IncomingCall call,
) async {
  final calls = ref.read(callsRepositoryProvider);
  if (calls == null || _busy) return;
  ref.invalidate(callHistoryProvider);
  try {
    if ((await calls.get(call.id)).state != 'ringing') return;
  } on Exception {
    return;
  }
  final navigator = router.routerDelegate.navigatorKey.currentState;
  if (navigator == null || _busy) return;
  await navigator.push(
    MaterialPageRoute<void>(builder: (_) => IncomingCallScreen(call)),
  );
}

/// Name and picture of the other person, over the dark background of calls.
class _Peer extends ConsumerWidget {
  const _Peer(this.chatId, this.status);

  final String chatId;
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(chatsProvider).byId(chatId);
    final name = chat?.displayName ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 14,
      children: [
        PersonAvatar(chat?.username ?? '', name, radius: 56),
        Text(
          name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(status, style: const TextStyle(color: Colors.white70)),
      ],
    );
  }
}

Widget _round(
  IconData icon,
  String label,
  VoidCallback onPressed, {
  Color? color,
  bool on = false,
  double size = 62,
}) => IconButton.filled(
  tooltip: label,
  iconSize: size * 0.45,
  style: IconButton.styleFrom(
    backgroundColor: color ?? (on ? Colors.white : const Color(0x33FFFFFF)),
    foregroundColor: on ? _back : Colors.white,
    minimumSize: Size.square(size),
  ),
  onPressed: onPressed,
  icon: Icon(icon),
);

class IncomingCallScreen extends ConsumerStatefulWidget {
  const IncomingCallScreen(this.call, {super.key});

  final IncomingCall call;

  @override
  ConsumerState<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends ConsumerState<IncomingCallScreen> {
  Timer? _check;
  bool _accepted = false;
  final _tone = CallTone();
  int _seconds = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (answerAtOnce == widget.call.id) {
      answerAtOnce = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _accept();
      });
    }
    _busy = true;
    // On screen now: the notification must stop ringing.
    unawaited(clearNotices(widget.call.chatId, ['call']));
    final prefs = ref.read(preferencesProvider);
    if (prefs.vibrateCalls) HapticFeedback.vibrate();
    _tone.play(Tone.incoming, ringtone: prefs.ringtone);
    _check = Timer.periodic(const Duration(seconds: 2), (_) async {
      _seconds += 2;
      if (prefs.vibrateCalls) HapticFeedback.vibrate();
      try {
        final state =
            (await ref.read(callsRepositoryProvider)!.get(widget.call.id))
                .state;
        if (state != 'ringing') _close();
      } on Exception {
        // Offline for a moment: ask again.
      }
      if (_seconds >= 60) _close();
    });
  }

  void _close() {
    if (_done || !mounted) return;
    _done = true;
    _tone.stop();
    _busy = false;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _check?.cancel();
    _tone.stop();
    if (!_done) _busy = false;
    if (!_accepted) _leaveLock();
    super.dispose();
  }

  Future<void> _decline() async {
    final calls = ref.read(callsRepositoryProvider)!;
    _close();
    try {
      await calls.decline(widget.call.id);
    } on Exception {
      // The call then ends up as missed.
    }
  }

  void _accept() {
    if (_done) return;
    _done = true;
    _accepted = true;
    _check?.cancel();
    _tone.stop();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CallScreen(
          chatId: widget.call.chatId,
          video: widget.call.video,
          answering: widget.call,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: ColoredBox(
        color: _back,
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 80, width: double.infinity),
              _Peer(
                widget.call.chatId,
                widget.call.video ? l10n.incomingVideo : l10n.incomingAudio,
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 0, 40, 48),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _round(
                      Icons.call_end,
                      l10n.declineCall,
                      _decline,
                      color: Colors.red,
                      size: 76,
                    ),
                    _round(
                      widget.call.video ? Icons.videocam : Icons.call,
                      l10n.answerCall,
                      _accept,
                      color: const Color(0xFF1FA855),
                      size: 76,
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

class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({
    super.key,
    required this.chatId,
    required this.video,
    this.answering,
  });

  final String chatId;
  final bool video;

  /// Null when this device is the one calling.
  final IncomingCall? answering;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  Room? _room;
  EventsListener<RoomEvent>? _events;
  Timer? _tick;
  final _tone = CallTone();
  CallsRepository? _calls;
  String? _id;
  String? _notice;
  int _waited = 0;
  int _talked = 0;
  bool _answered = false;
  bool _over = false;
  bool _unreadable = false;
  bool _speaker = false;
  bool _front = true;

  @override
  void initState() {
    super.initState();
    _busy = true;
    _speaker = widget.video;
    _calls = ref.read(callsRepositoryProvider);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _second());
    if (widget.answering == null) _tone.play(Tone.outgoing);
    _connect();
  }

  Future<void> _connect() async {
    final calls = _calls!;
    final answering = widget.answering;
    final chats = ref.read(chatsProvider.notifier);
    try {
      final access = answering == null
          ? await calls.start(widget.chatId, video: widget.video)
          : await calls.answer(answering.id);
      _id = access.id;
      final key = answering?.key ?? newCallKey();
      final spare = ref
          .read(preferencesProvider)
          .callSaver
          .applies(await ref.read(networkProvider)());
      final keys = await BaseKeyProvider.create();
      await keys.setSharedKey(key);
      // With encryption set, the library refuses to connect where it cannot
      // encrypt: nothing is ever sent in clear to the media server.
      final room = Room(
        roomOptions: roomOptions(E2EEOptions(keyProvider: keys), spare: spare),
      );
      _room = room;
      _events = room.createListener()
        ..on<TrackE2EEStateEvent>((event) {
          _unreadable =
              event.state == E2EEState.kDecryptionFailed ||
              event.state == E2EEState.kMissingKey;
        })
        ..listen((event) {
          if (!mounted || _over) return;
          if (event is RoomDisconnectedEvent) {
            _finished();
          } else if (event is ParticipantDisconnectedEvent) {
            _hangUp();
          } else {
            if (room.remoteParticipants.isNotEmpty) {
              _answered = true;
              _tone.stop();
            }
            setState(() {});
          }
        });
      await room.connect(access.url, access.token);
      if (_over) return;
      // Rings the other device, now that the room is there.
      if (answering == null) {
        await chats.sendCall(
          widget.chatId,
          access.id,
          key,
          video: widget.video,
        );
      }
      if (_over) return;
      if (room.remoteParticipants.isNotEmpty) _answered = true;
      await room.startAudio();
      await _media(() => room.localParticipant?.setMicrophoneEnabled(true));
      if (widget.video) {
        await _media(() => room.localParticipant?.setCameraEnabled(true));
      }
      if (!kIsWeb) {
        await AudioManager.instance.setSpeakerOutputPreferred(_speaker);
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted || _over) return;
      final l10n = AppLocalizations.of(context);
      _hangUp(switch (error) {
        AuthFailure(reason: AuthFailureReason.notConfigured) => l10n.callsOff,
        AuthFailure(reason: AuthFailureReason.offline) => l10n.serverOffline,
        AuthFailure(status: 409) => l10n.callEnded,
        LiveKitE2EEException() => l10n.callNotEncryptable,
        _ => l10n.callFailed,
      });
    }
  }

  /// A refused microphone or camera leaves the call running.
  Future<void> _media(Future<Object?>? Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() => _notice = AppLocalizations.of(context).callNoMedia);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _second() async {
    if (_over || !mounted) return;
    if (_answered) {
      _tone.stop();
      setState(() => _talked++);
      return;
    }
    _waited++;
    final id = _id;
    if (id == null || widget.answering != null || _waited.isOdd) return;
    final l10n = AppLocalizations.of(context);
    if (_waited >= 45) {
      _hangUp(l10n.noAnswer);
      return;
    }
    try {
      final state = (await _calls!.get(id)).state;
      if (state == 'declined') _finished(l10n.callDeclined);
    } on Exception {
      // Ask again.
    }
  }

  /// Hangs up on the server, then leaves.
  Future<void> _hangUp([String? why]) async {
    final id = _id;
    _finished(why);
    if (id == null) return;
    try {
      await _calls!.end(id);
    } on Exception {
      // The media server closes an empty room by itself.
    }
  }

  void _finished([String? why]) {
    if (_over || !mounted) return;
    _over = true;
    _busy = false;
    if (why != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(why)));
    }
    ref.invalidate(callHistoryProvider);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _leaveLock();
    _tick?.cancel();
    _tone.stop();
    _events?.dispose();
    final room = _room;
    room?.disconnect().whenComplete(room.dispose);
    // Left by the back button: the other side must not ring on.
    if (!_over) {
      _busy = false;
      final id = _id;
      if (id != null) _calls?.end(id).ignore();
    }
    _over = true;
    super.dispose();
  }

  VideoTrack? _track(Participant? person) {
    for (final publication in person?.videoTrackPublications ?? const []) {
      final track = publication.track;
      if (track is VideoTrack && !publication.muted) return track;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final room = _room;
    final me = room?.localParticipant;
    final other = room?.remoteParticipants.values.firstOrNull;
    final theirs = _unreadable ? null : _track(other);
    final mine = _track(me);
    final mic = me?.isMicrophoneEnabled() ?? false;
    final camera = me?.isCameraEnabled() ?? false;
    final time =
        '${_talked ~/ 60}:${(_talked % 60).toString().padLeft(2, '0')}';
    final status =
        _notice ??
        (_unreadable
            ? l10n.callOtherKey
            : _answered
            ? time
            : widget.answering != null
            ? l10n.callConnecting
            : l10n.callRinging);
    final full = theirs ?? (_answered ? null : mine);
    return Scaffold(
      body: ColoredBox(
        color: _back,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (full != null) VideoTrackRenderer(full, fit: VideoViewFit.cover),
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 12, width: double.infinity),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 6,
                    children: [
                      const Icon(Icons.lock, size: 14, color: Colors.white70),
                      Text(
                        l10n.callEncrypted,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 48),
                  if (full == null)
                    _Peer(widget.chatId, status)
                  else
                    Text(
                      status,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(blurRadius: 6)],
                      ),
                    ),
                  const Spacer(),
                  if (mine != null && full != mine)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: 110,
                        height: 160,
                        margin: const EdgeInsets.all(16),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: VideoTrackRenderer(
                          mine,
                          fit: VideoViewFit.cover,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _round(
                          mic ? Icons.mic : Icons.mic_off,
                          mic ? l10n.muteMic : l10n.unmuteMic,
                          () => _media(() => me?.setMicrophoneEnabled(!mic)),
                          on: me != null && !mic,
                        ),
                        _round(
                          camera ? Icons.videocam : Icons.videocam_off,
                          camera ? l10n.cameraOff : l10n.cameraOn,
                          () => _media(() => me?.setCameraEnabled(!camera)),
                          on: camera,
                        ),
                        if (!kIsWeb) ...[
                          _round(
                            _speaker ? Icons.volume_up : Icons.volume_down,
                            l10n.speaker,
                            () {
                              setState(() => _speaker = !_speaker);
                              AudioManager.instance.setSpeakerOutputPreferred(
                                _speaker,
                              );
                            },
                            on: _speaker,
                          ),
                          if (mine is LocalVideoTrack)
                            _round(Icons.cameraswitch, l10n.switchCamera, () {
                              _front = !_front;
                              mine.setCameraPosition(
                                _front
                                    ? CameraPosition.front
                                    : CameraPosition.back,
                              );
                            }),
                        ],
                        _round(
                          Icons.call_end,
                          l10n.hangUp,
                          _hangUp,
                          color: Colors.red,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
