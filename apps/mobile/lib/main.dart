import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

void main() {
  // The open licences of the status fonts travel with the application.
  LicenseRegistry.addLicense(() async* {
    for (final font in const [
      'abrilfatface',
      'anton',
      'bangers',
      'greatvibes',
      'monoton',
      'bebasneue',
      'dancingscript',
      'lobster',
      'pacifico',
      'permanentmarker',
      'pressstart2p',
      'righteous',
      'satisfy',
    ]) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('assets/fonts/status/$font-LICENSE.txt'));
    }
  });
  runApp(const ProviderScope(child: GudVibApp()));
}
