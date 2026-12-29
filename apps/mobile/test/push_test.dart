import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/notifications/push_sync.dart';
import 'package:gudvib/features/settings/preferences.dart';

void main() {
  const chat = '3f2b8c1a-9d4e-4f6a-8b2c-1a2b3c4d5e6f';

  test('tells the server what not to announce', () {
    const prefs = Preferences(notifyGroups: false, mutedChats: [chat, 'demo']);
    expect(pushRegistration(prefs, 'phone', 'es'), {
      'token': 'phone',
      'language': 'es',
      'direct': true,
      'groups': false,
      'muted': [chat],
    });
    expect(pushRegistration(prefs, 'phone', 'de')!['language'], 'fr');
  });

  test('asks for nothing with everything off or a discreet icon', () {
    const off = Preferences(notifyChats: false, notifyGroups: false);
    expect(pushRegistration(off, 'phone', 'fr'), isNull);
    for (final icon in ['Notes', 'Calc', 'Weather']) {
      expect(
        pushRegistration(Preferences(appIcon: icon), 'phone', 'fr'),
        isNull,
      );
    }
    expect(
      pushRegistration(const Preferences(appIcon: 'Night'), 'phone', 'fr'),
      isNotNull,
    );
  });
}
