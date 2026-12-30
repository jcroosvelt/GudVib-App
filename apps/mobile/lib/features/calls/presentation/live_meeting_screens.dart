// Real meetings, end-to-end encrypted. Written in French directly, like the
// other meeting screens.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:livekit_client/livekit_client.dart' as lk show ConnectionState;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/connection.dart';
import '../../settings/preferences.dart';
import '../data/room_options.dart';
import '../../../app/theme/app_theme.dart';
import '../../auth/data/auth_repository.dart';
import '../data/meetings_repository.dart';

const _room = Color(0xFF101426);
const _tile = Color(0xFF262B40);

void openLiveMeetings(BuildContext context) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => const LiveMeetingHome()));

String _explain(Object error) => switch (error) {
  AuthFailure(reason: AuthFailureReason.offline) => 'Serveur injoignable.',
  AuthFailure(reason: AuthFailureReason.notConfigured) =>
    'Les réunions ne sont pas encore activées sur le serveur.',
  AuthFailure(reason: AuthFailureReason.tooManyRequests) =>
    'Trop d’essais. Patientez une minute.',
  AuthFailure(status: 404) => 'Réunion introuvable ou terminée.',
  LiveKitE2EEException() =>
    'Ce navigateur ne sait pas chiffrer une réunion : essayez-en un plus '
        'récent.',
  _ => 'La réunion n’a pas pu démarrer.',
};

class LiveMeetingHome extends ConsumerStatefulWidget {
  const LiveMeetingHome({super.key});

  @override
  ConsumerState<LiveMeetingHome> createState() => _LiveMeetingHomeState();
}

class _LiveMeetingHomeState extends ConsumerState<LiveMeetingHome> {
  final _invitation = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _invitation.dispose();
    super.dispose();
  }

  Future<void> _enter(Future<MeetingInvite?> Function() choose) async {
    final meetings = ref.read(meetingsRepositoryProvider);
    if (meetings == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    Room? room;
    try {
      final invite = await choose();
      if (invite == null) {
        setState(() => _error = 'Collez l’invitation complète.');
        return;
      }
      final access = await meetings.join(invite);
      final spare = ref
          .read(preferencesProvider)
          .callSaver
          .applies(await ref.read(networkProvider)());
      final keys = await BaseKeyProvider.create();
      await keys.setSharedKey(invite.key);
      // With encryption set, the library refuses to connect where it cannot
      // encrypt: nothing is ever sent in clear to the media server.
      room = Room(
        roomOptions: roomOptions(E2EEOptions(keyProvider: keys), spare: spare),
      );
      await room.connect(access.url, access.token);
      if (!mounted) {
        await room.dispose();
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LiveMeetingRoom(
            room: room!,
            invite: invite,
            // Only offered to the host; the server checks it again.
            onEnd: access.host ? () => meetings.end(invite.code) : null,
            onRemove: access.host
                ? (identity) => meetings.remove(invite.code, identity)
                : null,
          ),
        ),
      );
    } catch (error) {
      await room?.dispose();
      if (mounted) setState(() => _error = _explain(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Réunions')),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.m),
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: _busy
                ? null
                : () => _enter(
                    () => ref.read(meetingsRepositoryProvider)!.create(),
                  ),
            icon: const Icon(Icons.video_call),
            label: const Text('Nouvelle réunion'),
          ),
          const SizedBox(height: Spacing.m),
          TextField(
            inputFormatters: [LengthLimitingTextInputFormatter(300)],
            controller: _invitation,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Invitation reçue',
              hintText: 'abc-defg-hij#…',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: Spacing.s),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () =>
                      _enter(() async => MeetingInvite.parse(_invitation.text)),
            child: const Text('Participer'),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(Spacing.m),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: Spacing.m),
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
          const SizedBox(height: Spacing.l),
          Text(
            'Le son et l’image sont chiffrés de bout en bout : le serveur les '
            'transmet sans pouvoir les lire. L’invitation contient la clé : '
            'envoyez-la seulement aux personnes attendues, de préférence dans '
            'une discussion GudVib.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class LiveMeetingRoom extends StatefulWidget {
  const LiveMeetingRoom({
    super.key,
    required this.room,
    required this.invite,
    this.onEnd,
    this.onRemove,
  });

  /// Already connected; disposed when this screen closes.
  final Room room;
  final MeetingInvite invite;

  /// Null unless this person hosts the meeting.
  final Future<void> Function()? onEnd;
  final Future<void> Function(String identity)? onRemove;

  @override
  State<LiveMeetingRoom> createState() => _LiveMeetingRoomState();
}

class _LiveMeetingRoomState extends State<LiveMeetingRoom> {
  late final EventsListener<RoomEvent> _events;

  /// People whose media cannot be decrypted: their invitation has another key.
  final _unreadable = <String>{};
  String? _warning;

  Room get _call => widget.room;

  @override
  void initState() {
    super.initState();
    _events = _call.createListener()
      ..on<TrackE2EEStateEvent>((event) {
        final id = event.participant.identity;
        switch (event.state) {
          case E2EEState.kDecryptionFailed || E2EEState.kMissingKey:
            _unreadable.add(id);
          case E2EEState.kOk || E2EEState.kKeyRatcheted:
            _unreadable.remove(id);
          case _:
        }
      })
      ..listen((event) {
        if (!mounted) return;
        if (event is RoomDisconnectedEvent) {
          final message = switch (event.reason) {
            DisconnectReason.participantRemoved =>
              'L’organisateur vous a retiré de la réunion.',
            DisconnectReason.roomDeleted => 'La réunion est terminée.',
            _ => null,
          };
          if (message != null) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(message)));
          }
          // Also closes a dialog that would be open above the meeting.
          final route = ModalRoute.of(context);
          if (route != null && route.isActive) {
            Navigator.of(context)
              ..popUntil((r) => r == route)
              ..pop();
          }
          return;
        }
        setState(() {});
      });
    _start();
  }

  Future<void> _start() async {
    await _toggle(
      () async => _call.localParticipant?.setMicrophoneEnabled(true),
      'Micro non autorisé.',
    );
    await _toggle(
      () async => _call.localParticipant?.setCameraEnabled(true),
      'Caméra non autorisée.',
    );
  }

  Future<void> _toggle(
    Future<Object?> Function() action,
    String failure,
  ) async {
    try {
      await action();
      _warning = null;
    } catch (_) {
      _warning = failure;
    }
    if (mounted) setState(() {});
  }

  Future<void> _remove(Participant person) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Exclure ${person.name} ?'),
        content: const Text('Cette personne ne pourra plus revenir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Exclure'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _toggle(
      () => widget.onRemove!(person.identity),
      'Exclusion impossible.',
    );
  }

  Future<void> _leave() async {
    if (widget.onEnd == null) {
      Navigator.of(context).maybePop();
      return;
    }
    final everyone = await showDialog<bool>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Quitter la réunion'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Partir seulement'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Terminer pour tout le monde'),
          ),
        ],
      ),
    );
    if (everyone == null || !mounted) return;
    if (everyone) {
      // The media server then disconnects everyone, this screen included.
      await _toggle(widget.onEnd!, 'Impossible de terminer la réunion.');
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    _events.dispose();
    // Leave first, so that the others see it at once.
    _call.disconnect().whenComplete(_call.dispose);
    super.dispose();
  }

  Widget _person(Participant person, VideoTrack? video, {bool screen = false}) {
    final name = person.name.isEmpty ? 'Invité' : person.name;
    final label = person == _call.localParticipant ? '$name (vous)' : name;
    final unreadable = _unreadable.contains(person.identity);
    return Semantics(
      container: true,
      label: screen ? 'Écran de $label' : label,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ColoredBox(
          color: _tile,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (video != null && !unreadable)
                VideoTrackRenderer(
                  video,
                  fit: screen ? VideoViewFit.contain : VideoViewFit.cover,
                )
              else
                Center(
                  child: Icon(
                    unreadable ? Icons.lock : Icons.person,
                    color: Colors.white70,
                    size: 56,
                  ),
                ),
              if (!screen &&
                  widget.onRemove != null &&
                  person != _call.localParticipant)
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton(
                    tooltip: 'Exclure $name',
                    color: Colors.white,
                    icon: const Icon(Icons.person_remove),
                    onPressed: () => _remove(person),
                  ),
                ),
              Positioned(
                left: Spacing.s,
                bottom: Spacing.s,
                child: Row(
                  children: [
                    if (!screen && !person.isMicrophoneEnabled())
                      const Icon(Icons.mic_off, color: Colors.white, size: 18),
                    Text(
                      unreadable ? '$label : clé différente' : label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(blurRadius: 4)],
                      ),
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

  Widget _control(
    IconData icon,
    String label,
    VoidCallback onPressed, {
    Color? color,
  }) => IconButton.filled(
    tooltip: label,
    style: IconButton.styleFrom(
      backgroundColor: color ?? _tile,
      foregroundColor: Colors.white,
      minimumSize: const Size.square(52),
    ),
    onPressed: onPressed,
    icon: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    final me = _call.localParticipant;
    final tiles = <Widget>[];
    for (final Participant person in [
      ?me,
      ..._call.remoteParticipants.values,
    ]) {
      VideoTrack? camera;
      for (final publication in person.videoTrackPublications) {
        final track = publication.track;
        if (track is! VideoTrack || publication.muted) continue;
        if (publication.isScreenShare) {
          tiles.add(_person(person, track, screen: true));
        } else {
          camera = track;
        }
      }
      tiles.add(_person(person, camera));
    }
    final mic = me?.isMicrophoneEnabled() ?? false;
    final cam = me?.isCameraEnabled() ?? false;
    final sharing = me?.isScreenShareEnabled() ?? false;
    return Scaffold(
      backgroundColor: _room,
      appBar: AppBar(
        backgroundColor: _room,
        foregroundColor: Colors.white,
        title: Text(widget.invite.code),
        actions: [
          IconButton(
            tooltip: 'Copier l’invitation',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: widget.invite.text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invitation copiée')),
              );
            },
            icon: const Icon(Icons.person_add_alt_1),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: Spacing.s),
              child: Text(
                _warning ??
                    (_call.connectionState == lk.ConnectionState.reconnecting
                        ? 'Reconnexion…'
                        : 'Chiffré de bout en bout'),
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            Expanded(
              // Up to two people share the whole height; more make a grid.
              child: tiles.length <= 2
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.s,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Spacing.s,
                        children: [
                          for (final tile in tiles) Expanded(child: tile),
                        ],
                      ),
                    )
                  : GridView.count(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.s,
                      ),
                      crossAxisCount: 2,
                      childAspectRatio: 0.9,
                      mainAxisSpacing: Spacing.s,
                      crossAxisSpacing: Spacing.s,
                      children: tiles,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _control(
                    mic ? Icons.mic : Icons.mic_off,
                    mic ? 'Couper le micro' : 'Activer le micro',
                    () => _toggle(
                      () async => me?.setMicrophoneEnabled(!mic),
                      'Micro non autorisé.',
                    ),
                  ),
                  _control(
                    cam ? Icons.videocam : Icons.videocam_off,
                    cam ? 'Couper la caméra' : 'Activer la caméra',
                    () => _toggle(
                      () async => me?.setCameraEnabled(!cam),
                      'Caméra non autorisée.',
                    ),
                  ),
                  // Android needs a foreground service for this: web only.
                  if (kIsWeb)
                    _control(
                      sharing ? Icons.stop_screen_share : Icons.screen_share,
                      sharing ? 'Arrêter le partage' : 'Partager l’écran',
                      () => _toggle(
                        () async => me?.setScreenShareEnabled(!sharing),
                        'Partage d’écran refusé.',
                      ),
                    ),
                  _control(
                    Icons.call_end,
                    'Quitter',
                    _leave,
                    color: Colors.red,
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
