// The full screen statuses, for real ones and for those of the demo.
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'secure_screen.dart';

import '../../features/browser/link_card.dart';
import '../../features/browser/link_preview.dart';

import '../../app/theme/app_theme.dart';
import '../../features/chats/data/chat_models.dart';
import '../../features/chats/presentation/voice_player.dart';
import '../../features/media/data/media_models.dart';
import '../../features/media/presentation/media_views.dart';
import '../../l10n/app_localizations.dart';
import 'status_animation.dart';
import 'status_style.dart';
import 'avatar.dart';
import 'premium_badge.dart';
import '../../features/official/official.dart';

/// One screen of a status: a picture, or a text on a coloured background.
class StatusPart {
  const StatusPart.photo(this.text) : colors = null;
  const StatusPart.text(this.text, List<Color> this.colors);

  final String text;
  final List<Color>? colors;
}

class DemoStatus {
  const DemoStatus(
    this.name,
    this.ago,
    this.parts, {
    this.group = false,
    this.downloadable = false,
  });

  final String name;
  final String ago;
  final List<StatusPart> parts;
  final bool group;

  /// The owner lets others download it.
  final bool downloadable;
}

const _royal = [Color(0xFF0B45E6), Color(0xFF6A1B9A)];
const _dusk = [Color(0xFFB4461B), Color(0xFF9C2750)];
const _sea = [Color(0xFF00766C), Color(0xFF0A31B8)];

/// In the order the viewer goes through them.
const demoStatuses = [
  DemoStatus('Marie Dérilus', 'il y a 45 min', [
    StatusPart.photo('Week-end à la mer'),
    StatusPart.text('Qui vient samedi ? 🌴', _sea),
  ], downloadable: true),
  DemoStatus('Jean Baptiste', 'il y a 2 h', [
    StatusPart.text('Grosse journée, mais on tient 💪', _royal),
  ]),
  DemoStatus('Sophia Joseph', 'il y a 5 h', [
    StatusPart.text('Nouveau projet en route ✨', _dusk),
    StatusPart.photo('La vue ce matin'),
  ]),
  DemoStatus('La Famille', 'il y a 6 h', [
    StatusPart.text('Repas dimanche à midi 🍲', _dusk),
  ], group: true),
  DemoStatus('Amis de la plage', 'hier', [
    StatusPart.photo('Souvenir de dimanche'),
  ], group: true),
];

const _faint = TextStyle(color: Colors.white70, fontSize: 12);

/// One screen of a reel.
class ReelPart {
  const ReelPart({
    required this.id,
    required this.ago,
    this.text = '',
    this.colors,
    this.font,
    this.effect = TextEffect.none,
    this.motion = TextMotion.none,
    this.photo,
    this.media,
    this.loadMedia,
    this.voice,
    this.voiceLabel = '',
    this.sharedFrom,
    this.preview,
    this.noCapture = false,
    this.downloadable = false,
    this.liked = false,
    this.viewers,
  });

  final String id;
  final String ago;
  final String text;

  /// Background of a text or voice status.
  final List<Color>? colors;
  final String? font;
  final TextEffect effect;
  final TextMotion motion;

  /// Asset of a picture (demo only for now).
  final String? photo;
  final Future<Voice?> Function()? voice;

  /// Photo or video of a real status, with how to fetch it.
  final MediaRef? media;
  final MediaLoader? loadMedia;
  final String voiceLabel;

  /// Its author asks that it not be captured.
  final bool noCapture;

  /// What the first link of the text leads to.
  final LinkPreview? preview;

  /// Whose status this was, for one shared again. Said beside the time.
  final String? sharedFrom;
  final bool downloadable;
  final bool liked;

  /// Of mine: who saw it, and whether they liked it.
  final List<({String name, bool liked})>? viewers;
}

/// The statuses of one person or group, in order.
class Reel {
  const Reel({
    required this.key,
    required this.name,
    required this.parts,
    this.group = false,
    this.username = '',
    this.mine = false,
    this.image,
    this.photo = true,
    this.avatar,
    this.first = 0,
    this.official,
  });

  /// `team` or `ads`: an official account, which takes no answer.
  final String? official;

  /// Of the person shown, for their badge.
  final String username;

  /// Where to start: the first one not seen yet.
  final int first;

  /// Whose initials the avatar shows, when not [name].
  final String? avatar;

  final String key;
  final String name;
  final List<ReelPart> parts;
  final bool group;
  final bool mine;
  final Uint8List? image;

  /// Whether the avatar may be a picture of the demo.
  final bool photo;
}

/// What can be done from a status. Each returns what to tell the user.
abstract class ReelActions {
  const ReelActions();

  void shown(Reel reel, ReelPart part) {}
  Future<String?> like(Reel reel, ReelPart part, bool liked);
  Future<String?> reply(Reel reel, ReelPart part, String text);
  Future<String?> repost(Reel reel, ReelPart part);
  Future<String?> download(Reel reel, ReelPart part) async => null;
  Future<String?> delete(Reel reel, ReelPart part) async => null;
}

class _DemoActions extends ReelActions {
  const _DemoActions();

  static Future<String?> _say(String message) async =>
      '$message (démo : rien n’est envoyé)';

  @override
  Future<String?> like(Reel reel, ReelPart part, bool liked) async => null;
  @override
  Future<String?> reply(Reel reel, ReelPart part, String text) =>
      _say('Réponse envoyée en message privé');
  @override
  Future<String?> repost(Reel reel, ReelPart part) =>
      _say('Repartagé dans mon statut');
  @override
  Future<String?> download(Reel reel, ReelPart part) =>
      _say('Statut enregistré');
}

/// Opens the statuses of the demo, starting with the one of [name].
void openStatus(BuildContext context, String name) {
  final reels = [
    for (final status in demoStatuses)
      Reel(
        key: status.name,
        name: status.name,
        group: status.group,
        parts: [
          for (final (i, part) in status.parts.indexed)
            ReelPart(
              id: '${status.name} $i',
              ago: status.ago,
              text: part.text,
              colors: part.colors,
              photo: part.colors == null ? 'assets/demo/beach.jpg' : null,
              downloadable: status.downloadable,
            ),
        ],
      ),
  ];
  final at = reels.indexWhere((r) => r.name.startsWith(name));
  openReels(context, reels, at < 0 ? 0 : at, const _DemoActions());
}

void openReels(
  BuildContext context,
  List<Reel> reels,
  int start,
  ReelActions actions,
) {
  if (reels.isEmpty) return;
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => _StatusViewer(reels, start, actions),
    ),
  );
}

/// Full screen, from one contact to the next: swipe between contacts, touch a
/// side to move inside one, hold to pause.
class _StatusViewer extends StatefulWidget {
  const _StatusViewer(this.reels, this.start, this.actions);

  final List<Reel> reels;
  final int start;
  final ReelActions actions;

  @override
  State<_StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<_StatusViewer>
    with SingleTickerProviderStateMixin {
  late final _pages = PageController(initialPage: widget.start);
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
    animationBehavior: AnimationBehavior.preserve,
  );
  final _reply = TextEditingController();
  final _typing = FocusNode();
  late final _liked = <String>{
    for (final reel in widget.reels)
      for (final part in reel.parts)
        if (part.liked) part.id,
  };
  late var _contact = widget.start;
  late var _part = widget.reels[widget.start].first;

  /// With reduced motion, nothing moves on its own.
  bool get _auto => !MediaQuery.disableAnimationsOf(context);

  Reel get _reel => widget.reels[_contact];
  ReelPart get _current => _reel.parts[_part];

  @override
  void initState() {
    super.initState();
    _progress.addStatusListener((status) {
      if (status == AnimationStatus.completed) _next();
    });
    _typing.addListener(() => _typing.hasFocus ? _progress.stop() : _play());
    _seen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _play();
  }

  @override
  void dispose() {
    _progress.dispose();
    _pages.dispose();
    _reply.dispose();
    _typing.dispose();
    super.dispose();
  }

  /// A voice status waits for its listener.
  void _play() {
    if (mounted &&
        _auto &&
        !_typing.hasFocus &&
        _current.voice == null &&
        !(_current.media?.video ?? false)) {
      _progress.forward();
    }
  }

  /// After the frame: telling may redraw the screens underneath.
  void _seen() {
    final reel = _reel;
    final part = _current;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.actions.shown(reel, part),
    );
  }

  void _show(int part) {
    setState(() => _part = part);
    _progress.reset();
    _play();
    _seen();
  }

  void _turn(int contact) => _pages.animateToPage(
    contact,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  void _next() {
    if (_part < _reel.parts.length - 1) return _show(_part + 1);
    if (_contact < widget.reels.length - 1) return _turn(_contact + 1);
    Navigator.of(context).maybePop();
  }

  void _previous() {
    if (_part > 0) return _show(_part - 1);
    if (_contact > 0) return _turn(_contact - 1);
    _show(0);
  }

  Future<void> _tell(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await action();
    if (message == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _send() {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    final reel = _reel;
    final part = _current;
    _reply.clear();
    _typing.unfocus();
    _tell(() => widget.actions.reply(reel, part, text));
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    final reel = _reel;
    final part = _current;
    _progress.stop();
    await _tell(() => widget.actions.delete(reel, part));
    navigator.pop();
  }

  Future<void> _viewers(List<({String name, bool liked})> viewers) async {
    final l10n = AppLocalizations.of(context);
    _progress.stop();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                l10n.seenBy(viewers.length),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: viewers.isEmpty ? Text(l10n.seenByHint) : null,
            ),
            for (final viewer in viewers)
              ListTile(
                leading: Avatar(viewer.name, photo: false),
                title: Text(viewer.name),
                trailing: viewer.liked
                    ? Icon(
                        Icons.favorite,
                        color: Colors.redAccent,
                        semanticLabel: l10n.like,
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
    _play();
  }

  Widget _round(
    IconData icon,
    String label,
    VoidCallback onPressed, {
    Color color = Colors.white,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: IconButton.filled(
      tooltip: label,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black45,
        foregroundColor: color,
        minimumSize: const Size(50, 50),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
    ),
  );

  Widget _content(ReelPart part) {
    final colors = part.colors ?? statusGradients.first;
    if (part.media != null && part.text.isEmpty) {
      return const SizedBox.shrink();
    }
    if (part.photo != null || part.media != null) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 32),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          part.text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }
    final ink = inkOn(colors);
    final voice = part.voice;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 72),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (voice != null)
            Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(32),
              ),
              child: VoicePlayer(
                key: ValueKey(part.id),
                load: voice,
                label: part.voiceLabel,
                color: Colors.white,
                playLabel: AppLocalizations.of(context).play,
                pauseLabel: AppLocalizations.of(context).pause,
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                child: AnimatedStatusText(
                  StyledStatusText(
                    part.text,
                    font: part.font,
                    effect: part.effect,
                    color: ink,
                  ),
                  motion: part.motion,
                ),
              ),
            ),
          if (part.preview != null)
            Padding(
              padding: const EdgeInsets.only(top: Spacing.m),
              child: LinkCard(part.preview!),
            ),
        ],
      ),
    );
  }

  /// A real photo or video: whole, on black. Only the page in view plays.
  Widget _media(ReelPart part, bool current) {
    final media = part.media!;
    final thumb = media.thumbBytes;
    return ColoredBox(
      color: Colors.black,
      child: !current
          ? (thumb == null ? null : Image.memory(thumb, fit: BoxFit.contain))
          : LoadedMedia(
              key: ValueKey(part.id),
              load: part.loadMedia!,
              builder: (bytes) => media.video
                  ? VideoView(
                      bytes,
                      media.mime,
                      controls: false,
                      onEnded: () {
                        if (_auto && !_typing.hasFocus) _next();
                      },
                    )
                  : Image.memory(bytes, fit: BoxFit.contain),
            ),
    );
  }

  Widget _page(int index) {
    final reel = widget.reels[index];
    final part = reel.parts[index == _contact ? _part : reel.first];
    final photo = part.photo;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (tap) =>
          tap.localPosition.dx < MediaQuery.sizeOf(context).width / 3
          ? _previous()
          : _next(),
      onLongPressStart: (_) => _progress.stop(),
      onLongPressEnd: (_) => _play(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (part.media != null)
            _media(part, index == _contact)
          else if (photo != null)
            Image.asset(photo, fit: BoxFit.cover, excludeFromSemantics: true)
          else
            DecoratedBox(
              decoration: statusBackground(
                part.colors ?? statusGradients.first,
              ),
            ),
          Align(
            alignment: photo != null || part.media != null
                ? const Alignment(0, 0.62)
                : Alignment.center,
            child: _content(part),
          ),
        ],
      ),
    );
  }

  Widget _bars() => Row(
    children: [
      for (var i = 0; i < _reel.parts.length; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: AnimatedBuilder(
              animation: _progress,
              builder: (context, _) => LinearProgressIndicator(
                value: i < _part
                    ? 1
                    : i > _part
                    ? 0
                    : _progress.value,
                minHeight: 3,
                borderRadius: BorderRadius.circular(2),
                color: Colors.white,
                backgroundColor: Colors.white30,
              ),
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) =>
      SecureScreen(block: _current.noCapture, child: _screen(context));

  Widget _screen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reel = _reel;
    final part = _current;
    final liked = _liked.contains(part.id);
    final viewers = part.viewers;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pages,
                      itemCount: widget.reels.length,
                      onPageChanged: (contact) {
                        _contact = contact;
                        _show(widget.reels[contact].first);
                      },
                      itemBuilder: (context, index) => _page(index),
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.black54, Colors.transparent],
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 6, 24),
                          child: Column(
                            children: [
                              _bars(),
                              const SizedBox(height: Spacing.s),
                              Row(
                                children: [
                                  if (reel.official case final kind?)
                                    OfficialAvatar(kind, radius: 20)
                                  else
                                    Avatar(
                                      reel.avatar ?? reel.name,
                                      radius: 20,
                                      group: reel.group,
                                      image: reel.image,
                                      photo: reel.photo,
                                    ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          spacing: 4,
                                          children: [
                                            Flexible(
                                              child: PremiumName(
                                                reel.name,
                                                username: reel.username,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            if (reel.official != null)
                                              const OfficialBadge(),
                                          ],
                                        ),
                                        Row(
                                          spacing: 4,
                                          children: [
                                            Text(part.ago, style: _faint),
                                            if (part.sharedFrom
                                                case final from?) ...[
                                              const Text('·', style: _faint),
                                              Icon(
                                                Icons.repeat,
                                                size: 14,
                                                color: _faint.color,
                                                semanticLabel:
                                                    AppLocalizations.of(context)
                                                        .repost,
                                              ),
                                              Flexible(
                                                child: Text(
                                                  from,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: _faint,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const CloseButton(color: Colors.white),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!reel.mine && reel.official == null)
                      Positioned(
                        right: 10,
                        bottom: 12,
                        child: Column(
                          children: [
                            _round(
                              liked ? Icons.favorite : Icons.favorite_border,
                              liked ? l10n.unlike : l10n.like,
                              () {
                                setState(
                                  () => liked
                                      ? _liked.remove(part.id)
                                      : _liked.add(part.id),
                                );
                                _tell(
                                  () => widget.actions.like(reel, part, !liked),
                                );
                              },
                              color: liked ? Colors.redAccent : Colors.white,
                            ),
                            _round(
                              Icons.repeat,
                              l10n.repost,
                              () => _tell(
                                () => widget.actions.repost(reel, part),
                              ),
                            ),
                            if (part.downloadable)
                              _round(
                                Icons.download,
                                l10n.download,
                                () => _tell(
                                  () => widget.actions.download(reel, part),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (reel.mine)
              Padding(
                padding: const EdgeInsets.all(Spacing.s),
                child: Row(
                  children: [
                    if (viewers != null)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _viewers(viewers),
                        icon: const Icon(Icons.visibility_outlined),
                        label: Text(l10n.seenBy(viewers.length)),
                      ),
                    const Spacer(),
                    IconButton(
                      tooltip: l10n.deleteStatus,
                      color: Colors.white,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: _delete,
                    ),
                  ],
                ),
              )
            else if (reel.official == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  12,
                  Spacing.s,
                  12,
                  Spacing.s,
                ),
                child: TextField(
                  controller: _reply,
                  focusNode: _typing,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: l10n.writeMessage,
                    hintStyle: const TextStyle(color: Colors.white70),
                    filled: true,
                    fillColor: Colors.white12,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    suffixIcon: IconButton(
                      tooltip: l10n.send,
                      color: Colors.white,
                      icon: const Icon(Icons.send),
                      onPressed: _send,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
