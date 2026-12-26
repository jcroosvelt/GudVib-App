// Statuses have no server yet: demo content, nothing is sent or saved.
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import 'avatar.dart';
import 'premium_badge.dart';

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

/// Opens the statuses, starting with the one of [name].
void openStatus(BuildContext context, String name) {
  final at = demoStatuses.indexWhere((s) => s.name.startsWith(name));
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => _StatusViewer(at < 0 ? 0 : at)),
  );
}

/// Full screen, from one contact to the next: swipe between contacts, touch a
/// side to move inside one, hold to pause.
class _StatusViewer extends StatefulWidget {
  const _StatusViewer(this.start);

  final int start;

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
  final _liked = <String>{};
  late var _contact = widget.start;
  var _part = 0;

  /// With reduced motion, nothing moves on its own.
  bool get _auto => !MediaQuery.disableAnimationsOf(context);

  DemoStatus get _status => demoStatuses[_contact];

  @override
  void initState() {
    super.initState();
    _progress.addStatusListener((status) {
      if (status == AnimationStatus.completed) _next();
    });
    _typing.addListener(() => _typing.hasFocus ? _progress.stop() : _play());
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

  void _play() {
    if (mounted && _auto && !_typing.hasFocus) _progress.forward();
  }

  void _show(int part) {
    setState(() => _part = part);
    _progress.reset();
    _play();
  }

  void _turn(int contact) => _pages.animateToPage(
    contact,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  void _next() {
    if (_part < _status.parts.length - 1) return _show(_part + 1);
    if (_contact < demoStatuses.length - 1) return _turn(_contact + 1);
    Navigator.of(context).maybePop();
  }

  void _previous() {
    if (_part > 0) return _show(_part - 1);
    if (_contact > 0) return _turn(_contact - 1);
    _show(0);
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('$message (démo : rien n’est envoyé)')),
    );

  void _send() {
    if (_reply.text.trim().isEmpty) return;
    _reply.clear();
    _typing.unfocus();
    _say('Réponse envoyée en message privé');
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

  Widget _background(StatusPart part) {
    final colors = part.colors;
    if (colors == null) {
      return Image.asset(
        'assets/demo/beach.jpg',
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
    );
  }

  Widget _page(int index) {
    final status = demoStatuses[index];
    final part = status.parts[index == _contact ? _part : 0];
    final photo = part.colors == null;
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
          _background(part),
          Align(
            alignment: photo ? const Alignment(0, 0.62) : Alignment.center,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: photo
                  ? BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(16),
                    )
                  : null,
              child: Text(
                part.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: photo ? 18 : 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bars() => Row(
    children: [
      for (var i = 0; i < _status.parts.length; i++)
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
  Widget build(BuildContext context) {
    final status = _status;
    final liked = _liked.contains(status.name);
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
                      itemCount: demoStatuses.length,
                      onPageChanged: (contact) {
                        _contact = contact;
                        _show(0);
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
                                  Avatar(
                                    status.name,
                                    radius: 20,
                                    group: status.group,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        PremiumName(
                                          status.name,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          status.ago,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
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
                    Positioned(
                      right: 10,
                      bottom: 12,
                      child: Column(
                        children: [
                          _round(
                            liked ? Icons.favorite : Icons.favorite_border,
                            liked ? 'Je n’aime plus' : 'J’aime',
                            () => setState(
                              () => liked
                                  ? _liked.remove(status.name)
                                  : _liked.add(status.name),
                            ),
                            color: liked ? Colors.redAccent : Colors.white,
                          ),
                          _round(
                            Icons.repeat,
                            'Repartager',
                            () => _say('Repartagé dans mon statut'),
                          ),
                          if (status.downloadable)
                            _round(
                              Icons.download,
                              'Télécharger',
                              () => _say('Statut enregistré'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, Spacing.s, 12, Spacing.s),
              child: TextField(
                controller: _reply,
                focusNode: _typing,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Écrire un message…',
                  hintStyle: const TextStyle(color: Colors.white70),
                  filled: true,
                  fillColor: Colors.white12,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  suffixIcon: IconButton(
                    tooltip: 'Envoyer',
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
