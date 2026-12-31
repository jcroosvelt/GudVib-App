import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gudvib/app/router.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

class _Chats extends ChatsController {
  final asked = <String>[];
  final answers = <Completer<void>>[];

  @override
  ChatsState build() => ChatsState(
    loading: false,
    conversations: [
      Conversation(id: 'c1', username: 'sarah', displayName: 'Sarah Louis'),
    ],
  );

  @override
  Future<void> send(String chatId, String text, {String? replyTo}) {
    asked.add(text);
    answers.add(Completer<void>());
    return answers.last.future;
  }

  @override
  Future<void> writing(String chatId) async {}
}

void main() {
  testWidgets('one can write and send while a message is still leaving', (
    tester,
  ) async {
    final chats = _Chats();
    await pumpApp(tester, overrides: [chatsProvider.overrideWith(() => chats)]);
    GoRouter.of(tester.element(find.text('Sarah Louis')))
        .push(Routes.chat('c1'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField).last;
    String written() => tester.widget<TextField>(field).controller!.text;

    Future<void> send(String text) async {
      await tester.enterText(field, text);
      await tester.pump();
      await tester.tap(find.byTooltip('Envoyer'));
      await tester.pump();
    }

    await send('un');
    expect(written(), isEmpty);
    await send('deux');
    expect(written(), isEmpty);
    // One after the other, in the order written.
    expect(chats.asked, ['un']);
    chats.answers.first.complete();
    await tester.pumpAndSettle();
    expect(chats.asked, ['un', 'deux']);

    // What fails comes back to the field.
    chats.answers.last.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(written(), 'deux');
  });
}
