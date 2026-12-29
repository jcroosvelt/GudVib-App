import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// How to come up: true with the camera, false by voice, null not at all.
/// A broadcast of sound only takes voices.
Future<bool?> askToJoin(BuildContext context, {required bool video}) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              l10n.liveAsk,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(video ? l10n.liveAskBody : l10n.liveAskBodyVoice),
          ),
          if (video)
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: Text(l10n.liveAskCamera),
              onTap: () => Navigator.pop(context, true),
            ),
          ListTile(
            leading: const Icon(Icons.mic_none),
            title: Text(l10n.liveAskVoice),
            onTap: () => Navigator.pop(context, false),
          ),
        ],
      ),
    ),
  );
}
