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
    yield const LicenseEntryWithLineBreaks(
      ['lomiri-sounds'],
      'Sonneries et sons de message : Xylo, Rhodes, Mallet, Slick, Soft delay, '
      'Positive, Blip, Marimbach, Harp arp, Harmonics, Bliss, Melody piano — '
      'Canonical Ltd., licence CC BY-SA 3.0 ; Sintonia — Mauricio Duarte, '
      'licence CC BY 4.0 ; Call me — auteur anonyme, CC0 1.0. Convertis en '
      'mono pour GudVib.\n'
      'https://gitlab.com/ubports/core/lomiri-sounds\n'
      'https://creativecommons.org/licenses/by-sa/3.0/\n'
      'https://creativecommons.org/licenses/by/4.0/',
    );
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
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Noto Color Emoji',
    ], await rootBundle.loadString('assets/fonts/emoji/LICENSE'));
  });
  // Waits while a delivery run in the background finishes.
  await startDelivery();
  runApp(const ProviderScope(child: GudVibApp()));
}
