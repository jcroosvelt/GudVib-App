import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/live_invite.dart';
import 'live_stage.dart';

/// Chosen before going live: sound or picture, and a title.
class LiveSetupScreen extends StatefulWidget {
  const LiveSetupScreen({
    super.key,
    required this.audience,
    required this.onStart,
  });

  /// How many connections will be told.
  final int audience;
  final void Function(BuildContext context, bool video, String title) onStart;

  @override
  State<LiveSetupScreen> createState() => _LiveSetupScreenState();
}

class _LiveSetupScreenState extends State<LiveSetupScreen> {
  final _title = TextEditingController();
  var _video = true;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final nobody = widget.audience == 0;

    Widget line(IconData icon, String text, {Color? color}) => Padding(
      padding: const EdgeInsets.only(top: Spacing.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color ?? scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.liveSetupTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.m),
        children: [
          Container(
            height: 150,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: liveBack,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 12,
              children: [
                Icon(
                  _video ? Icons.videocam : Icons.mic,
                  color: Colors.white,
                  size: 52,
                ),
                const LiveBadge(),
              ],
            ),
          ),
          const SizedBox(height: Spacing.m),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.videocam_outlined),
                label: Text(l10n.liveVideo),
              ),
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.mic_none),
                label: Text(l10n.liveAudio),
              ),
            ],
            selected: {_video},
            onSelectionChanged: (s) => setState(() => _video = s.first),
          ),
          const SizedBox(height: Spacing.m),
          TextField(
            controller: _title,
            maxLength: LiveInvite.maxTitle,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.liveTitleHint,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          line(
            Icons.group_outlined,
            nobody ? l10n.liveNoAudience : l10n.liveAudience(widget.audience),
            color: nobody ? scheme.error : null,
          ),
          line(Icons.lock_outline, l10n.liveEncrypted),
          const SizedBox(height: Spacing.l),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: liveRed,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: nobody
                ? null
                : () => widget.onStart(context, _video, _title.text.trim()),
            icon: const Icon(Icons.sensors),
            label: Text(l10n.liveStartAction),
          ),
        ],
      ),
    );
  }
}
