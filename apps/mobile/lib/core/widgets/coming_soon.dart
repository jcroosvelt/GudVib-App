import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Demo mode only: the honest answer of a control whose feature does not
/// exist yet.
void comingSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).comingSoon)),
    );
}
