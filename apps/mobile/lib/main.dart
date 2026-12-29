import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'features/delivery/delivery.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The open licences of the status fonts and of the emoji list travel with
  // the application.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'emojibase-data',
    ], await rootBundle.loadString('assets/emoji/LICENSE'));
  });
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
  // Waits while a delivery run in the background finishes.
  await startDelivery();
  runApp(const ProviderScope(child: GudVibApp()));
}
