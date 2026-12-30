import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/home_widget/home_widget.dart';
import 'package:gudvib/l10n/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('fr'));
  Conversation chat(
    String name, {
    int minute = 0,
    bool locked = false,
    bool archived = false,
    int unread = 0,
  }) => Conversation(
    id: name,
    displayName: name,
    locked: locked,
    archived: archived,
    unread: unread,
    messages: [
      ChatMessage(
        id: '$name-1',
        mine: false,
        text: 'secret text',
        sentAt: DateTime(2026, 1, 1, 10, minute),
      ),
    ],
  );
  Map<String, Object?> content({
    bool signedIn = true,
    bool hasCode = false,
    String appIcon = 'Default',
  }) => homeWidgetContent(
    l10n: l10n,
    signedIn: signedIn,
    hasCode: hasCode,
    appIcon: appIcon,
    conversations: [
      chat('Ancienne', minute: 1),
      chat('Récente', minute: 9, unread: 2),
      chat('Cachée', locked: true),
      chat('Rangée', archived: true),
    ],
  );

  test('latest names and counts, never a text or a hidden conversation', () {
    final shown = content();
    expect(shown['chats'], [
      {'id': 'Récente', 'name': 'Récente', 'unread': 2},
      {'id': 'Ancienne', 'name': 'Ancienne', 'unread': 0},
    ]);
    expect(shown.toString(), isNot(contains('secret')));
  });

  test('no name behind a code, under a disguise or signed out', () {
    expect(content(hasCode: true)['chats'], isNull);
    expect(content(hasCode: true)['actions'], isNotNull);
    expect(content(appIcon: 'Calc'), {'title': '', 'note': l10n.widgetOpen});
    expect(content(signedIn: false)['chats'], isNull);
  });
}
