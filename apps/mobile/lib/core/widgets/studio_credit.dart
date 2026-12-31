import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';

/// Who makes GudVib; touching it opens the studio's site.
class StudioCredit extends StatelessWidget {
  const StudioCredit({this.style, super.key});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => launchUrl(
      Uri.parse('https://www.jcmultimedia.online'),
      mode: LaunchMode.externalApplication,
    ),
    child: Text(AppLocalizations.of(context).developedBy, style: style),
  );
}
