import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('preferences survive being written and read', () {
    const chosen = Preferences(
      themeMode: ThemeMode.dark,
      messageScale: 1.3,
      messageColor: 2,
      chatTheme: 4,
      enterSends: false,
      reduceMotion: true,
      boldText: true,
    );
    expect(Preferences.fromJson(chosen.toJson()).toJson(), chosen.toJson());
    expect(Preferences.fromJson({}).enterSends, isTrue);
  });
}
