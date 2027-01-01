import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gudvib/app/router.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/auth/data/session_store.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/delivery/delivery.dart';
import 'package:gudvib/features/scheduled/scheduled.dart';
import 'package:gudvib/features/scheduled/scheduled_files.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

class _Store implements SessionStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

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
  Future<void> send(
    String chatId,
    String text, {
    String? replyTo,
    String? messageId,
    bool forwarded = false,
  }) {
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
    // Both are in the conversation at once, though neither has left: this is
    // what a weak network looks like.
    expect(find.textContaining('un', findRichText: true), findsWidgets);
    expect(find.textContaining('deux', findRichText: true), findsWidgets);
    expect(find.byIcon(Icons.schedule), findsNWidgets(2));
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

  testWidgets('a long press on send keeps the message for later', (
    tester,
  ) async {
    final chats = _Chats();
    final kept = ScheduledStore(_Store(), MemoryScheduledFiles(), 'moi');
    await pumpApp(
      tester,
      overrides: [
        chatsProvider.overrideWith(() => chats),
        scheduledStoreProvider.overrideWithValue(kept),
        wakeProvider.overrideWithValue((_, _) async {}),
      ],
    );
    GoRouter.of(tester.element(find.text('Sarah Louis')))
        .push(Routes.chat('c1'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Joyeux anniversaire');
    await tester.pumpAndSettle();
    await tester.longPress(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    // Tomorrow, so that the hour is surely to come.
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    if (tomorrow.day == 1) {
      await tester.tap(find.byTooltip('Mois suivant'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('${tomorrow.day}').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Une seule fois'));
    await tester.pumpAndSettle();
    expect(find.text('1 envoi programmé'), findsOneWidget);
    expect(chats.asked, isEmpty);
    expect((await kept.all()).single.text, 'Joyeux anniversaire');
    // It can be taken back.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 envoi programmé'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Supprimer'));
    await tester.pumpAndSettle();
    expect(await kept.all(), isEmpty);
  });
}
