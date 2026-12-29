import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/presentation/chats_screen.dart';
import 'package:gudvib/features/chats/presentation/shared_media_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Conversation _chat(String id, String name, {bool archived = false}) =>
    Conversation(
      id: id,
      username: id,
      displayName: name,
      archived: archived,
      messages: [
        ChatMessage(
          id: 'm$id',
          text: 'voir https://example.org/page.',
          sentAt: DateTime(2026, 12, 29),
          mine: true,
        ),
      ],
    );

class _Fake extends ChatsController {
  @override
  ChatsState build() => ChatsState(
    loading: false,
    conversations: [_chat('a', 'Nadia'), _chat('b', 'Paul', archived: true)],
  );
}

Widget _app(Widget home) => ProviderScope(
  overrides: [chatsProvider.overrideWith(_Fake.new)],
  child: MaterialApp(
    locale: const Locale('fr'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: home,
  ),
);

void main() {
  test('an archived conversation stays archived once saved', () {
    final saved = _chat('b', 'Paul', archived: true).toJson();
    expect(Conversation.fromJson(saved).archived, isTrue);
  });

  testWidgets('an archived conversation steps aside, behind one row', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const Scaffold(body: ConversationList())));
    await tester.pump();
    expect(find.text('Nadia'), findsOneWidget);
    expect(find.text('Paul'), findsNothing);
    await tester.tap(find.text('Archivées (1)'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Paul'), findsOneWidget);
  });

  testWidgets('the links of a conversation are gathered', (tester) async {
    await tester.pumpWidget(_app(const SharedMediaScreen('a')));
    await tester.pump();
    expect(find.text('Rien de partagé'), findsOneWidget);
    await tester.tap(find.text('Liens'));
    await tester.pumpAndSettle();
    // Without the full stop that ends the sentence.
    expect(find.text('https://example.org/page'), findsOneWidget);
  });
}
