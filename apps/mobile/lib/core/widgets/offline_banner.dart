import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// A tiny wheel: the application is looking for the network. What is shown
/// meanwhile comes from the device.
class NetworkSpinner extends StatelessWidget {
  const NetworkSpinner({super.key, this.size = 12});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(
      strokeWidth: 1.6,
      semanticsLabel: AppLocalizations.of(context).waitingNetwork,
    ),
  );
}

/// The wheel above a list.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 6),
    child: Center(child: NetworkSpinner()),
  );
}
