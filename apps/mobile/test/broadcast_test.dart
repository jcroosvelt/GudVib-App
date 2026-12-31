import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/broadcast/broadcasts.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

class _Lists extends BroadcastsController {
  @override
  List<Broadcast> build() => [
    Broadcast(
      id: '1',
      name: 'Chorale',
      members: const ['sarah', 'paul'],
      sent: [
        BroadcastSent(
          text: 'Répétition samedi',
          at: DateTime(2026, 12, 30, 18),
          copies: const [('c-sarah', 'm1'), ('c-paul', 'm2')],
        ),
      ],
    ),
  ];
}

Conversation _chat(String username, String id, int status) => Conversation(
  id: 'c-$username',
  username: username,
  displayName: username,
  messages: [
    ChatMessage(
      id: id,
      text: 'Répétition samedi',
      sentAt: DateTime(2026, 12, 30, 18),
      mine: true,
      status: status,
    ),
  ],
);

class _Chats extends ChatsController {
  @override
  ChatsState build() => ChatsState(
    loading: false,
    conversations: [
      _chat('sarah', 'm1', ChatMessage.read),
      _chat('paul', 'm2', ChatMessage.delivered),
    ],
  );
}

void main() {
  testWidgets('a broadcast is among the discussions, with its views', (
    tester,
  ) async {
    await pumpApp(
      tester,
      overrides: [
        chatsProvider.overrideWith(_Chats.new),
        broadcastsProvider.overrideWith(_Lists.new),
      ],
    );
    await tester.tap(find.text('Chorale'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Répétition samedi'), findsWidgets);
    // One of the two has read it.
    expect(find.text('1'), findsWidgets);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
  });
}
