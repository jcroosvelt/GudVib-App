// Meetings, demo only: no camera, microphone or network is used. Written in
// French directly, like the other previews.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../demo/demo_data.dart';

const _code = 'gud-vibe-abc';
const _others = ['Marie Dérilus', 'Jean Baptiste', 'Sophia Joseph'];
const _room = Color(0xFF101426);
const _tile = Color(0xFF262B40);

void _push(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

void _demo(BuildContext context, String what) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text('$what (démo)')));

void openMeetings(BuildContext context) => _push(context, const MeetingHome());

class MeetingHome extends StatelessWidget {
  const MeetingHome({super.key});

  Future<void> _new(BuildContext context) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, (icon, label)) in const [
              (Icons.link, 'Créer un lien pour plus tard'),
              (Icons.video_call, 'Démarrer une réunion instantanée'),
              (Icons.event, 'Programmer une réunion'),
            ].indexed)
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.pop(context, i),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == 1) return _push(context, const GreenRoom(_code));
    if (choice == 2) {
      final date = await showDatePicker(
        context: context,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      );
      if (date != null && context.mounted) {
        _demo(context, 'Réunion programmée');
      }
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lien de votre réunion'),
        content: const SelectableText(_code),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(const ClipboardData(text: _code));
              Navigator.pop(context);
            },
            child: const Text('Copier'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Réunions')),
    body: ListView(
      padding: const EdgeInsets.all(Spacing.m),
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _new(context),
                icon: const Icon(Icons.video_call),
                label: const Text('Nouvelle réunion'),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.m),
        TextField(
          inputFormatters: [LengthLimitingTextInputFormatter(40)],
          textInputAction: TextInputAction.go,
          onSubmitted: (code) {
            if (code.trim().isNotEmpty) _push(context, GreenRoom(code.trim()));
          },
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.keyboard),
            labelText: 'Rejoindre avec un code',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: Spacing.l),
        const Text(
          'Aujourd’hui',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        for (final (title, time) in const [
          ('Point d’équipe', '10:00 – 10:30'),
          ('Famille du dimanche', '18:00 – 19:00'),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(title),
            subtitle: Text(time),
            trailing: TextButton(
              onPressed: () => _push(context, const GreenRoom(_code)),
              child: const Text('Rejoindre'),
            ),
          ),
      ],
    ),
  );
}

/// A round control of a meeting; crossed out in red when off.
class _Control extends StatelessWidget {
  const _Control({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.alert = false,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool alert;
  final bool active;

  @override
  Widget build(BuildContext context) => IconButton.filled(
    tooltip: label,
    style: IconButton.styleFrom(
      minimumSize: const Size(52, 52),
      backgroundColor: alert
          ? const Color(0xFFD92D3A)
          : active
          ? const Color(0xFFA9C1FF)
          : _tile,
      foregroundColor: active ? _room : Colors.white,
    ),
    onPressed: onPressed,
    icon: Icon(icon),
  );
}

/// Where camera and microphone are checked before entering.
class GreenRoom extends StatefulWidget {
  const GreenRoom(this.code, {super.key});

  final String code;

  @override
  State<GreenRoom> createState() => _GreenRoomState();
}

class _GreenRoomState extends State<GreenRoom> {
  var _mic = true;
  var _camera = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.code)),
    body: Padding(
      padding: const EdgeInsets.all(Spacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: _tile,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: _camera
                          ? const Avatar('Alex Démo', radius: 56)
                          : const Text(
                              'La caméra est désactivée',
                              style: TextStyle(color: Colors.white),
                            ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Control(
                          icon: _mic ? Icons.mic : Icons.mic_off,
                          label: _mic ? 'Couper le micro' : 'Activer le micro',
                          alert: !_mic,
                          onPressed: () => setState(() => _mic = !_mic),
                        ),
                        const SizedBox(width: Spacing.m),
                        _Control(
                          icon: _camera ? Icons.videocam : Icons.videocam_off,
                          label: _camera
                              ? 'Couper la caméra'
                              : 'Activer la caméra',
                          alert: !_camera,
                          onPressed: () => setState(() => _camera = !_camera),
                        ),
                        const SizedBox(width: Spacing.m),
                        _Control(
                          icon: Icons.blur_on,
                          label: 'Flouter l’arrière-plan',
                          onPressed: () =>
                              _demo(context, 'Arrière-plan flouté'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Spacing.m),
          const Text(
            'Marie et Jean participent déjà',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Spacing.s),
          FilledButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) =>
                    MeetingRoom(widget.code, mic: _mic, camera: _camera),
              ),
            ),
            child: const Text('Participer'),
          ),
          TextButton.icon(
            onPressed: () => _demo(context, 'Vous présentez votre écran'),
            icon: const Icon(Icons.present_to_all),
            label: const Text('Présenter'),
          ),
        ],
      ),
    ),
  );
}

class MeetingRoom extends StatefulWidget {
  const MeetingRoom(
    this.code, {
    super.key,
    required this.mic,
    required this.camera,
  });

  final String code;
  final bool mic;
  final bool camera;

  @override
  State<MeetingRoom> createState() => _MeetingRoomState();
}

class _MeetingRoomState extends State<MeetingRoom> {
  late var _mic = widget.mic;
  late var _camera = widget.camera;
  var _hand = false;
  var _captions = false;
  var _presenting = false;
  var _recording = false;
  var _mutedAll = false;
  String? _reaction;
  final _messages = <String>['Marie : Bonjour à tous 👋'];

  void _sheet(Widget Function(BuildContext, StateSetter) child) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(child: child(context, update)),
        ),
      ),
    );
  }

  void _chat() => _sheet(
    (context, update) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ListTile(
          title: Text('Messages de la réunion'),
          subtitle: Text('Visibles pendant la réunion seulement'),
        ),
        for (final message in _messages) ListTile(title: Text(message)),
        Padding(
          padding: const EdgeInsets.all(Spacing.m),
          child: TextField(
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(1000)],
            textInputAction: TextInputAction.send,
            onSubmitted: (text) {
              if (text.trim().isEmpty) return;
              update(() => _messages.add('Vous : ${text.trim()}'));
            },
            decoration: const InputDecoration(
              hintText: 'Envoyer un message à tous',
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ],
    ),
  );

  void _people() => _sheet(
    (context, update) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text('Participants (${_others.length + 1})'),
          trailing: TextButton(
            onPressed: () {
              update(() {});
              setState(() => _mutedAll = true);
            },
            child: const Text('Couper tous les micros'),
          ),
        ),
        for (final name in ['Vous (organisateur)', ..._others])
          ListTile(leading: Avatar(name), title: Text(name)),
        ListTile(
          leading: const Icon(Icons.person_add_alt),
          title: const Text('Ajouter des personnes'),
          onTap: () => _demo(context, 'Invitation envoyée'),
        ),
      ],
    ),
  );

  void _more() => _sheet((context, update) {
    void pick(VoidCallback action) {
      Navigator.pop(context);
      action();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final emoji in ['👍', '❤️', '😂', '👏', '🎉', '😮'])
              TextButton(
                onPressed: () => pick(() => setState(() => _reaction = emoji)),
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
          ],
        ),
        for (final (icon, label, action) in <(IconData, String, VoidCallback)>[
          (
            Icons.present_to_all,
            _presenting ? 'Arrêter la présentation' : 'Présenter à l’écran',
            () => setState(() => _presenting = !_presenting),
          ),
          (
            Icons.closed_caption,
            _captions ? 'Désactiver les sous-titres' : 'Sous-titres',
            () => setState(() => _captions = !_captions),
          ),
          (Icons.chat, 'Messages', _chat),
          (Icons.people, 'Participants', _people),
          (
            Icons.radio_button_checked,
            _recording ? 'Arrêter l’enregistrement' : 'Enregistrer',
            () => setState(() => _recording = !_recording),
          ),
          (
            Icons.info_outline,
            'Détails de la réunion',
            () => _demo(context, 'Code : ${widget.code}'),
          ),
        ])
          ListTile(
            dense: true,
            leading: Icon(icon),
            title: Text(label),
            onTap: () => pick(action),
          ),
      ],
    );
  });

  Widget _person(String name, {required bool muted, required bool video}) =>
      Container(
        decoration: BoxDecoration(
          color: _tile,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: video
                    ? Avatar(name == 'Vous' ? Demo.myName : name, radius: 34)
                    : const Icon(Icons.videocam_off, color: Colors.white54),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                if (muted)
                  const Icon(Icons.mic_off, size: 16, color: Colors.white70),
              ],
            ),
          ],
        ),
      );

  Widget _banner(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _room,
    body: SafeArea(
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: Spacing.m),
              Expanded(
                child: Text(
                  widget.code,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
              if (_recording)
                const Icon(
                  Icons.fiber_manual_record,
                  color: Colors.redAccent,
                  semanticLabel: 'Enregistrement en cours',
                ),
              IconButton(
                tooltip: 'Changer de caméra',
                color: Colors.white,
                onPressed: () => _demo(context, 'Caméra changée'),
                icon: const Icon(Icons.cameraswitch),
              ),
              IconButton(
                tooltip: 'Haut-parleur',
                color: Colors.white,
                onPressed: () => _demo(context, 'Haut-parleur'),
                icon: const Icon(Icons.volume_up),
              ),
            ],
          ),
          if (_presenting) _banner('Vous présentez votre écran'),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.8,
                children: [
                  _person('Vous', muted: !_mic, video: _camera),
                  for (final name in _others)
                    _person(
                      name,
                      muted: _mutedAll || name == 'Sophia Joseph',
                      video: true,
                    ),
                ],
              ),
            ),
          ),
          if (_reaction != null)
            Text(_reaction!, style: const TextStyle(fontSize: 34)),
          if (_hand) _banner('✋ Vous avez levé la main'),
          if (_captions)
            _banner('Marie : On commence par le programme de samedi.'),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _Control(
                  icon: _mic ? Icons.mic : Icons.mic_off,
                  label: _mic ? 'Couper le micro' : 'Activer le micro',
                  alert: !_mic,
                  onPressed: () => setState(() => _mic = !_mic),
                ),
                _Control(
                  icon: _camera ? Icons.videocam : Icons.videocam_off,
                  label: _camera ? 'Couper la caméra' : 'Activer la caméra',
                  alert: !_camera,
                  onPressed: () => setState(() => _camera = !_camera),
                ),
                _Control(
                  icon: Icons.back_hand,
                  label: _hand ? 'Baisser la main' : 'Lever la main',
                  active: _hand,
                  onPressed: () => setState(() => _hand = !_hand),
                ),
                _Control(
                  icon: Icons.more_vert,
                  label: 'Plus d’options',
                  onPressed: _more,
                ),
                _Control(
                  icon: Icons.call_end,
                  label: 'Quitter',
                  alert: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
