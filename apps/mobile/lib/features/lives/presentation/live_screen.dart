// One broadcast on the media server, led or watched. Sound, picture and
// comments are encrypted with a key the server never sees.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;
import 'package:material_ui/material_ui.dart';

import '../../../core/network/connection.dart';
import '../../settings/preferences.dart';
import '../../calls/data/room_options.dart';
import '../../../core/widgets/secure_screen.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../calls/data/calls_repository.dart' show newCallKey;
import '../../chats/chats_controller.dart';
import '../../chats/data/messaging.dart';
import '../data/live_invite.dart';
import '../data/lives_repository.dart';
import 'live_ask_sheet.dart';
import 'live_stage.dart';

/// Only one broadcast screen at a time on a device.
bool _open = false;

/// Comments kept on screen.
const _kept = 50;

/// Conversations given the key before their people are told.
const _round = 20;

Future<void> _push(BuildContext context, Widget screen) async {
  if (_open) return;
  _open = true;
  try {
    await Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
  } finally {
    _open = false;
  }
}

/// Goes live to the people of [chatIds].
Future<void> hostLive(
  BuildContext context, {
  required bool video,
  required String title,
  required List<String> chatIds,
}) => _push(
  context,
  LiveScreen.host(video: video, title: title, chatIds: chatIds),
);

/// Watches what [invite] announced.
Future<void> watchLive(BuildContext context, LiveInvite invite) => _push(
  context,
  SecureScreen(block: invite.noCapture, child: LiveScreen.viewer(invite)),
);

class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen.host({
    super.key,
    required this.video,
    required this.title,
    required this.chatIds,
  }) : invite = null;

  LiveScreen.viewer(LiveInvite this.invite, {super.key})
    : video = invite.video,
      title = invite.title,
      chatIds = const [];

  /// Null for whoever leads the broadcast.
  final LiveInvite? invite;
  final bool video;
  final String title;
  final List<String> chatIds;

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  late final LivesRepository? _lives;
  Room? _room;
  EventsListener<RoomEvent>? _events;
  String? _id;
  Timer? _ping;
  Timer? _gone;
  var _over = false;
  var _connected = false;
  var _seenHost = false;
  var _unreadable = false;
  var _refused = false;
  var _front = true;
  var _hearts = 0;
  final _comments = <LiveComment>[];

  /// For the host: who asks to come up (with the camera or not), and who is
  /// there, by their name in the room.
  final _asks = <String, bool>{};
  final _guests = <String>{};

  /// For a viewer: what I asked for, until the answer.
  bool? _wants;
  var _onStage = false;
  var _filming = false;

  bool get _hosting => widget.invite == null;

  @override
  void initState() {
    super.initState();
    _lives = ref.read(livesRepositoryProvider);
    _keepOn(true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _connect());
  }

  /// The screen stays lit: the camera stops when it sleeps.
  static Future<void> _keepOn(bool on) async {
    if (kIsWeb) return;
    try {
      await screenChannel.invokeMethod<void>('keepOn', on);
    } on Exception {
      // The screen then sleeps as usual.
    }
  }

  Future<void> _connect() async {
    final lives = _lives;
    if (lives == null || !mounted) return;
    try {
      final invite = widget.invite;
      final access = invite == null
          ? await lives.start(video: widget.video)
          : await lives.watch(invite.id);
      _id = access.id;
      if (!mounted || _over) {
        if (_hosting) unawaited(_endOnServer());
        return;
      }
      if (_hosting) {
        _ping = Timer.periodic(const Duration(seconds: 30), (_) => _stillOn());
      }
      final key = invite?.key ?? newCallKey();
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
        ..on<DataReceivedEvent>(_received)
        ..on<ParticipantPermissionsUpdatedEvent>((event) {
          if (event.participant is LocalParticipant && !_hosting) {
            _rights(event.permissions.canPublish);
          }
        })
        ..on<ParticipantDisconnectedEvent>((event) {
          _asks.remove(event.participant.identity);
          _guests.remove(event.participant.identity);
        })
        ..listen((event) {
          if (!mounted || _over) return;
          if (event is RoomDisconnectedEvent) {
            _ended();
            return;
          }
          if (!_hosting && _connected) _lookForHost();
          setState(() {});
        });
      await room.connect(access.url, access.token);
      if (!mounted || _over) return;
      await room.startAudio();
      if (!kIsWeb) await AudioManager.instance.setSpeakerOutputPreferred(true);
      if (_hosting) {
        final me = room.localParticipant;
        await _media(() => me?.setMicrophoneEnabled(true));
        if (widget.video) await _media(() => me?.setCameraEnabled(true));
      }
      if (!mounted || _over) return;
      setState(() => _connected = true);
      if (_hosting) {
        await _tell(access.id, key);
      } else {
        _lookForHost();
      }
    } catch (error) {
      if (!mounted || _over) return;
      final l10n = AppLocalizations.of(context);
      _leave(switch (error) {
        AuthFailure(reason: AuthFailureReason.notConfigured) => l10n.liveOff,
        AuthFailure(reason: AuthFailureReason.offline) => l10n.serverOffline,
        // The subscription ended meanwhile.
        AuthFailure(status: 403) when _hosting => l10n.livePremium,
        // Over, or no longer open to me.
        AuthFailure(status: 404) => l10n.liveEnded,
        LiveKitE2EEException() => l10n.liveUnreadable,
        _ => l10n.liveFailed,
      });
    }
  }

  /// Gives the key to the connections, a few at a time: the first ones can
  /// come in without waiting for the last.
  Future<void> _tell(String id, String key) async {
    final messaging = ref.read(chatsProvider).messaging;
    if (messaging == null) return;
    for (var from = 0; from < widget.chatIds.length; from += _round) {
      if (!mounted || _over) return;
      final reached = await messaging.shareLive(
        widget.chatIds.skip(from).take(_round).toList(),
        id: id,
        key: key,
        video: widget.video,
        title: widget.title,
      );
      if (_over) return;
      if (reached.isNotEmpty) await _lives!.announce(id, reached);
    }
  }

  Future<void> _stillOn() async {
    final id = _id;
    if (id == null || _over) return;
    try {
      await _lives!.ping(id);
    } on AuthFailure catch (error) {
      if (error.status == 404) _ended();
    }
  }

  /// Said by the server in the right given to the host.
  static bool _leads(Participant person) => person.metadata == 'host';

  RemoteParticipant? get _host =>
      _room?.remoteParticipants.values.where(_leads).firstOrNull;

  /// A viewer leaves a while after the broadcaster did.
  void _lookForHost() {
    final onAir = _host?.trackPublications.isNotEmpty ?? false;
    if (onAir) {
      _seenHost = true;
      _gone?.cancel();
      _gone = null;
    } else {
      _gone ??= Timer(Duration(seconds: _seenHost ? 20 : 40), _ended);
    }
  }

  void _received(DataReceivedEvent event) {
    final from = event.participant;
    if (!mounted || _over || from == null || event.topic != 'live') return;
    final Object? content;
    try {
      content = jsonDecode(utf8.decode(event.data));
    } on FormatException {
      return;
    }
    switch (content) {
      case {'t': 'c', 'text': final String text}
          when text.isNotEmpty && text.length <= LiveComment.maxLength:
        _add(LiveComment(from.name, text));
      case {'t': 'h'}:
        setState(() => _hearts++);
      case {'t': 'ask', 'video': final bool video}
          when _hosting && _asks.length < _kept:
        setState(() => _asks[from.identity] = video && widget.video);
      // Stopped asking, or left the stage.
      case {'t': 'down'} when _hosting:
        final was = _guests.remove(from.identity);
        setState(() => _asks.remove(from.identity));
        if (was) unawaited(_stage(from.identity, false));
      case {'t': 'no'} when !_hosting && _leads(from) && _wants != null:
        setState(() => _wants = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).liveRefused)),
        );
    }
  }

  void _add(LiveComment comment) => setState(() {
    _comments.add(comment);
    if (_comments.length > _kept) _comments.removeAt(0);
  });

  Future<void> _say(Map<String, Object?> content, {String? to}) async {
    try {
      await _room?.localParticipant?.publishData(
        utf8.encode(jsonEncode(content)),
        reliable: true,
        topic: 'live',
        destinationIdentities: to == null ? null : [to],
      );
    } catch (_) {
      // Only a message: the broadcast goes on.
    }
  }

  Future<void> _ask() async {
    final video = await askToJoin(context, video: widget.video);
    final host = _host;
    if (video == null || host == null || !mounted || _over) return;
    setState(() => _wants = video);
    await _say({'t': 'ask', 'video': video}, to: host.identity);
  }

  /// Takes back a request, or leaves the stage.
  Future<void> _stepDown() async {
    final host = _host;
    setState(() {
      _wants = null;
      _onStage = false;
    });
    await _room?.localParticipant?.unpublishAllTracks();
    if (host != null) await _say({'t': 'down'}, to: host.identity);
  }

  /// The server gave or took back my right to send. Nothing is switched on
  /// that I did not ask for.
  Future<void> _rights(bool canSend) async {
    final me = _room?.localParticipant;
    if (me == null || !mounted || _over) return;
    final video = _wants;
    if (canSend && video != null) {
      setState(() {
        _wants = null;
        _onStage = true;
        _filming = video;
        _refused = false;
      });
      await _media(() => me.setMicrophoneEnabled(true));
      if (video) await _media(() => me.setCameraEnabled(true));
    } else if (!canSend && _onStage) {
      setState(() => _onStage = false);
      await me.unpublishAllTracks();
    }
  }

  /// The host's answer to a request, or the end of a visit.
  Future<void> _stage(String identity, bool on) async {
    final id = _id;
    if (id == null) return;
    try {
      await _lives!.stage(id, identity, on);
    } on Exception {
      if (!mounted || _over) return;
      setState(() => _guests.remove(identity));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).liveFailed)),
      );
    }
  }

  void _accept(String identity) {
    if (_guests.length >= liveMaxGuests) return;
    setState(() {
      _asks.remove(identity);
      _guests.add(identity);
    });
    unawaited(_stage(identity, true));
  }

  void _refuse(String identity) {
    setState(() => _asks.remove(identity));
    unawaited(_say({'t': 'no'}, to: identity));
  }

  void _comment(String text) {
    _add(LiveComment(AppLocalizations.of(context).you, text));
    _say({'t': 'c', 'text': text});
  }

  void _heart() {
    setState(() => _hearts++);
    _say({'t': 'h'});
  }

  /// A refused microphone or camera leaves the broadcast running.
  Future<void> _media(Future<Object?>? Function() action) async {
    try {
      await action();
    } catch (_) {
      _refused = true;
    }
    if (mounted) setState(() {});
  }

  Future<void> _endOnServer() async {
    final id = _id;
    if (id == null) return;
    try {
      await _lives!.end(id);
    } on Exception {
      // Without news from this device, the server ends it by itself.
    }
  }

  /// Ended by someone else, or by the network.
  void _ended() {
    if (!mounted || _over) return;
    if (_hosting) unawaited(_endOnServer());
    _leave(AppLocalizations.of(context).liveEnded);
  }

  void _leave([String? message]) {
    if (_over || !mounted) return;
    setState(() => _over = true);
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      // Also closes a question that would be open above.
      Navigator.of(context)
        ..popUntil((r) => r == route)
        ..pop();
    }
  }

  Future<void> _close() async {
    if (!_hosting) return _leave();
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.liveEndTitle),
        content: Text(l10n.liveEndBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: liveRed),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.liveEndAction),
          ),
        ],
      ),
    );
    if (yes != true || !mounted || _over) return;
    unawaited(_endOnServer());
    _leave();
  }

  @override
  void dispose() {
    _ping?.cancel();
    _gone?.cancel();
    // Closed by the system rather than by the person.
    if (_hosting && !_over) unawaited(_endOnServer());
    _events?.dispose();
    final room = _room;
    room?.disconnect().whenComplete(room.dispose);
    _keepOn(false);
    super.dispose();
  }

  /// The camera of [person], while it sends.
  static VideoTrack? _camera(Participant? person) {
    for (final publication
        in person?.videoTrackPublications ?? const <TrackPublication>[]) {
      final track = publication.track;
      if (track is VideoTrack && !publication.muted) return track;
    }
    return null;
  }

  static Widget? _picture(VideoTrack? track) =>
      track == null ? null : VideoTrackRenderer(track, fit: VideoViewFit.cover);

  /// Those beside the host: me first when I am one of them.
  List<LiveGuest> _onTheStage(String you) {
    final auth = ref.read(authProvider);
    final mine = auth is SignedIn ? auth.account : null;
    final room = _room;
    final me = room?.localParticipant;
    if (room == null) return const [];
    return [
      if (_onStage && me != null)
        LiveGuest(
          name: you,
          avatar: mine == null
              ? null
              : PersonAvatar(mine.username, mine.displayName, radius: 24),
          picture: _picture(_camera(me)),
          mic: me.isMicrophoneEnabled(),
        ),
      for (final person in room.remoteParticipants.values)
        if (!_leads(person) &&
            (_hosting
                ? _guests.contains(person.identity)
                : person.trackPublications.isNotEmpty))
          LiveGuest(
            name: person.name,
            avatar: PersonAvatar(person.name, person.name, radius: 24),
            picture: _picture(_camera(person)),
            mic: person.isMicrophoneEnabled(),
            onRemove: _hosting
                ? () {
                    setState(() => _guests.remove(person.identity));
                    unawaited(_stage(person.identity, false));
                  }
                : null,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invite = widget.invite;
    final auth = ref.watch(authProvider);
    final chat = invite == null
        ? null
        : ref.watch(chatsProvider).byId(invite.chatId);
    final name = invite == null
        ? (auth is SignedIn ? auth.account.displayName : '')
        : chat?.displayName ?? '';
    final username = invite == null
        ? (auth is SignedIn ? auth.account.username : '')
        : chat?.username ?? '';
    final room = _room;
    final me = room?.localParticipant;
    final others = room?.remoteParticipants.values ?? const [];
    // Everyone but the host, me among them when I watch.
    final viewers = _hosting
        ? others.length
        : others.where((p) => !_leads(p)).length + 1;
    // My own controls, when I send.
    final sending = _connected && (_hosting || _onStage);
    final track = _camera(_hosting ? me : _host);
    final mine = _camera(me);
    final withCamera = _hosting ? widget.video : _filming;
    return PopScope(
      canPop: !_hosting || _over,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close();
      },
      child: LiveStage(
        name: name,
        title: widget.title,
        avatar: PersonAvatar(username, name, radius: 22),
        hosting: _hosting,
        viewers: _connected ? viewers : 0,
        comments: _comments,
        hearts: _hearts,
        picture: _picture(track),
        guests: _onTheStage(l10n.you),
        asks: [
          for (final MapEntry(key: identity, value: video) in _asks.entries)
            LiveAsk(
              name: room?.getParticipantByIdentity(identity)?.name ?? '',
              video: video,
              onAccept: _guests.length < liveMaxGuests
                  ? () => _accept(identity)
                  : null,
              onRefuse: () => _refuse(identity),
            ),
        ],
        stand: _onStage
            ? LiveStand.onStage
            : _wants != null
            ? LiveStand.asking
            : LiveStand.watching,
        onAsk: _connected && _seenHost ? _ask : null,
        onCancelAsk: _stepDown,
        onStepDown: _stepDown,
        notice: !_connected
            ? l10n.liveConnecting
            : _refused
            ? l10n.liveMediaRefused
            : _unreadable
            ? l10n.liveUnreadable
            : _gone != null
            ? l10n.liveInterrupted
            : null,
        mic: _hosting || _onStage ? me?.isMicrophoneEnabled() ?? false : true,
        camera: me?.isCameraEnabled() ?? false,
        onComment: _connected ? _comment : null,
        onHeart: _connected ? _heart : null,
        onClose: _close,
        onMic: sending
            ? () => _media(
                () => me?.setMicrophoneEnabled(!me.isMicrophoneEnabled()),
              )
            : null,
        onCamera: sending && withCamera
            ? () => _media(() => me?.setCameraEnabled(!me.isCameraEnabled()))
            : null,
        onFlip: sending && !kIsWeb && mine is LocalVideoTrack
            ? () {
                _front = !_front;
                mine.setCameraPosition(
                  _front ? CameraPosition.front : CameraPosition.back,
                );
              }
            : null,
      ),
    );
  }
}
