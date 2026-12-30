import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Who makes GudVib; touching it opens the studio's site.
class StudioCredit extends StatelessWidget {
  const StudioCredit({this.style, super.key});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => launchUrl(
      Uri.parse('https://jcmultimedia.online'),
      mode: LaunchMode.externalApplication,
    ),
    child: Text('Powered by JC Multimedia Studio', style: style),
  );
}
