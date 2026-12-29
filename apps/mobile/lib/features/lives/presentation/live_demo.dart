// A broadcast of the demo: nothing is captured, sent or received.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/avatar.dart';
import '../../../l10n/app_localizations.dart';
import 'live_ask_sheet.dart';
import 'live_setup_screen.dart';
import 'live_stage.dart';

/// Chooses, then shows the screen of whoever broadcasts.
void startDemoLive(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveSetupScreen(
          audience: 128,
          onStart: (setup, video, title) => Navigator.of(setup).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => DemoLive(
                name: 'Alex Demo',
                title: title,
                video: video,
                hosting: true,
              ),
            ),
          ),
        ),
      ),
    );

class DemoLive extends StatefulWidget {
  const DemoLive({
    super.key,
    required this.name,
    required this.title,
    required this.video,
    this.hosting = false,
  });

  final String name;
  final String title;
  final bool video;
  final bool hosting;

  @override
  State<DemoLive> createState() => _DemoLiveState();
}

class _DemoLiveState extends State<DemoLive> {
  final _comments = [
    const LiveComment('Marie Dérilus', 'Quelle belle vue !'),
    const LiveComment('David Jean', 'Bonsoir tout le monde'),
    const LiveComment('Sophia Joseph', 'On entend très bien 👌'),
  ];
  var _hearts = 0;
  var _mic = true;
  var _camera = true;

  /// Someone asking the demo host to come up, until answered.
  late var _asking = widget.hosting;
  var _guest = false;
  var _stand = LiveStand.watching;
  Timer? _answer;

  @override
  void dispose() {
    _answer?.cancel();
    super.dispose();
  }

  /// The demo host says yes after a moment.
  Future<void> _ask() async {
    final video = await askToJoin(context, video: widget.video);
    if (video == null || !mounted) return;
    setState(() => _stand = LiveStand.asking);
    _answer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _stand = LiveStand.onStage);
    });
  }

  void _leaveStage() {
    _answer?.cancel();
    setState(() => _stand = LiveStand.watching);
  }

  @override
  Widget build(BuildContext context) => LiveStage(
    name: widget.name,
    title: widget.title,
    avatar: Avatar(widget.name, radius: 22),
    hosting: widget.hosting,
    viewers: 34,
    comments: _comments,
    hearts: _hearts,
    picture: widget.video && _camera
        ? Image.asset('assets/demo/sunset.jpg', fit: BoxFit.cover)
        : null,
    mic: _mic,
    camera: _camera,
    onComment: (text) => setState(
      () => _comments.add(LiveComment(AppLocalizations.of(context).you, text)),
    ),
    onHeart: () => setState(() => _hearts++),
    onClose: () => Navigator.of(context).pop(),
    onMic: () => setState(() => _mic = !_mic),
    onCamera: widget.video ? () => setState(() => _camera = !_camera) : null,
    guests: [
      if (_guest)
        LiveGuest(
          name: 'Marie Dérilus',
          picture: widget.video
              ? Image.asset('assets/demo/marie.jpg', fit: BoxFit.cover)
              : null,
          onRemove: () => setState(() => _guest = false),
        ),
      if (_stand == LiveStand.onStage)
        LiveGuest(
          name: AppLocalizations.of(context).you,
          avatar: const Avatar('Alex Demo', radius: 24),
          mic: _mic,
        ),
    ],
    asks: [
      if (_asking)
        LiveAsk(
          name: 'Marie Dérilus',
          video: widget.video,
          onAccept: () => setState(() {
            _asking = false;
            _guest = true;
          }),
          onRefuse: () => setState(() => _asking = false),
        ),
    ],
    stand: _stand,
    onAsk: _ask,
    onCancelAsk: _leaveStage,
    onStepDown: _leaveStage,
  );
}
