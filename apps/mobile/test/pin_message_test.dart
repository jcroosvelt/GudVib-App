import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gudvib/app/router.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

class _Chats extends ChatsController {
  final chat = Conversation(
    id: 'c1',
    username: 'sarah',
    displayName: 'Sarah Louis',
    messages: [
      ChatMessage(
        id: 'm1',
        text: 'rendez-vous à 8 h',
        sentAt: DateTime(2026, 12, 29, 20),
        mine: false,
      ),
    ],
  );

  @override
  ChatsState build() => ChatsState(loading: false, conversations: [chat]);

  @override
  Future<void> edit(String chatId, void Function(Conversation c) change) async {
    change(chat);
    state = ChatsState(loading: false, conversations: [chat]);
  }
}

void main() {
  testWidgets('a message is pinned at the top, then unpinned', (tester) async {
    await pumpApp(tester, overrides: [chatsProvider.overrideWith(_Chats.new)]);
    GoRouter.of(tester.element(find.text('Sarah Louis')))
        .push(Routes.chat('c1'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Désépingler'), findsNothing);

    await tester.longPress(find.textContaining('rendez-vous').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Épingler'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Désépingler'), findsOneWidget);

    await tester.tap(find.byTooltip('Désépingler'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Désépingler'), findsNothing);
  });
}
