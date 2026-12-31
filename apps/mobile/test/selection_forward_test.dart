import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gudvib/app/router.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

ChatMessage _message(String id, String text, {bool mine = false}) =>
    ChatMessage(
      id: id,
      text: text,
      sentAt: DateTime(2026, 12, 29, 20),
      mine: mine,
    );

class _Chats extends ChatsController {
  _Chats(this.sent);

  /// What was asked of the network.
  final List<String> sent;

  final chat = Conversation(
    id: 'c1',
    username: 'sarah',
    displayName: 'Sarah Louis',
    messages: [_message('m1', 'Bonjour'), _message('m2', 'À demain')],
  );
  final other = Conversation(
    id: 'c2',
    username: 'paul',
    displayName: 'Paul Jean',
    messages: [_message('m3', 'Salut')],
  );

  @override
  ChatsState build() =>
      ChatsState(loading: false, conversations: [chat, other]);

  @override
  Future<void> edit(String chatId, void Function(Conversation c) change) async {
    change(chat);
    state = ChatsState(loading: false, conversations: [chat, other]);
  }

  @override
  Future<bool> forward(String from, ChatMessage message, String to) async {
    sent.add('forward ${message.id} $to');
    return true;
  }

  @override
  Future<int> publishStatus({
    String text = '',
    int background = 0,
    int font = 0,
    String effect = 'none',
    String motion = 'none',
    Voice? voice,
    MediaDraft? media,
    bool downloadable = false,
    int days = 1,
    String? group,
  }) async {
    sent.add('status $text');
    return 1;
  }

  @override
  Future<void> react(String chatId, String messageId, String emoji) async {
    sent.add('react $messageId $emoji');
  }
}

Future<(_Chats, List<String>)> _open(WidgetTester tester) async {
  final sent = <String>[];
  final chats = _Chats(sent);
  await pumpApp(tester, overrides: [chatsProvider.overrideWith(() => chats)]);
  GoRouter.of(tester.element(find.text('Sarah Louis').first))
      .push(Routes.chat('c1'));
  await tester.pumpAndSettle();
  return (chats, sent);
}

Future<void> _hold(WidgetTester tester, String text) async {
  await tester.longPress(find.textContaining(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('held down, a message can be reacted to', (tester) async {
    final (_, sent) = await _open(tester);
    await _hold(tester, 'Bonjour');
    expect(find.byTooltip('Transférer'), findsOneWidget);
    await tester.tap(find.text('👍'));
    await tester.pumpAndSettle();
    expect(sent, ['react m1 👍']);
    expect(find.byTooltip('Transférer'), findsNothing);
  });

  testWidgets('two messages go to a chat and to my status', (tester) async {
    final (_, sent) = await _open(tester);
    await _hold(tester, 'Bonjour');
    await tester.tap(find.textContaining('À demain').last, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    // Reactions are for one message only.
    expect(find.text('👍'), findsNothing);
    await tester.tap(find.byTooltip('Transférer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mon statut'));
    await tester.tap(find.text('Paul Jean'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(sent, [
      'forward m1 c2',
      'forward m2 c2',
      'status Bonjour',
      'status À demain',
    ]);
  });

  testWidgets('starred, copied, then deleted for me', (tester) async {
    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text']);
        }
        return null;
      },
    );
    final (chats, _) = await _open(tester);

    await _hold(tester, 'Bonjour');
    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();
    expect(chats.chat.message('m1')!.starred, isTrue);

    await _hold(tester, 'Bonjour');
    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copier'));
    await tester.pumpAndSettle();
    expect(copied, ['Bonjour']);

    await _hold(tester, 'Bonjour');
    await tester.tap(find.byTooltip('Supprimer pour moi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer pour moi').last);
    await tester.pumpAndSettle();
    expect(chats.chat.message('m1'), isNull);
    expect(chats.chat.message('m2'), isNotNull);
  });
}
