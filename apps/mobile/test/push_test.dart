import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/notifications/push_sync.dart';
import 'package:gudvib/features/settings/preferences.dart';

void main() {
  const chat = '3f2b8c1a-9d4e-4f6a-8b2c-1a2b3c4d5e6f';

  test('tells the server what not to announce', () {
    const prefs = Preferences(
      notifyGroups: false,
      notifyReactions: false,
      mutedChats: [chat, 'demo'],
      statusMuted: [chat, 'me'],
    );
    expect(pushRegistration(prefs, 'phone', 'es'), {
      'token': 'phone',
      'rich': true,
      'language': 'es',
      'direct': true,
      'groups': false,
      'channels': true,
      'statuses': true,
      'reactions': false,
      'requests': true,
      'joined': true,
      'pinned': true,
      'mutedStatuses': [chat],
      'muted': [chat],
    });
    expect(pushRegistration(prefs, 'phone', 'de')!['language'], 'fr');
  });

  test('asks for nothing with everything off or a discreet icon', () {
    const off = Preferences(
      notifyChats: false,
      notifyGroups: false,
      notifyChannels: false,
      notifyStatuses: false,
      notifyReactions: false,
      notifyRequests: false,
      notifyJoined: false,
      notifyPinned: false,
    );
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

  test('counts on the tab what the settings ask', () {
    const chats = [
      (unread: 3, muted: false),
      (unread: 2, muted: true),
      (unread: 0, muted: false),
    ];
    expect(const Preferences().badgeOf(chats), 3);
    expect(const Preferences(badgeMuted: true).badgeOf(chats), 5);
    expect(const Preferences(badgeMessages: false).badgeOf(chats), 1);
    expect(const Preferences(badgeShown: false).badgeOf(chats), 0);
  });

  test('a reset puts back the settings and forgets the exceptions', () {
    const changed = Preferences(
      notifyChats: false,
      repeatMinutes: 30,
      mutedChats: [chat],
      statusMuted: [chat],
      bubbleCorners: 4,
    );
    final reset = changed.resetNotifications();
    expect(reset.notifyChats, isTrue);
    expect(reset.repeatMinutes, 0);
    expect(reset.mutedChats, isEmpty);
    expect(reset.statusMuted, isEmpty);
    expect(reset.bubbleCorners, 4);
  });
}
