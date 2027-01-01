import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/app/router.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

class _Chats extends ChatsController {
  static String? renamed;

  @override
  Future<void> rename(String chatId, String name) async => renamed = name;

  @override
  ChatsState build() => ChatsState(
    loading: false,
    conversations: [
      Conversation(id: 'c1', username: 'sarah', displayName: 'Sarah Louis'),
    ],
  );
}

class _Account extends DemoAccountRepository {
  @override
  Future<Person?> person(String username) async => const Person(
    username: 'sarah',
    displayName: 'Sarah Louis',
    bio: 'Photographe à Jacmel',
  );
}

void main() {
  testWidgets('the name in a conversation opens the profile', (tester) async {
    await pumpApp(
      tester,
      overrides: [
        chatsProvider.overrideWith(_Chats.new),
        accountRepositoryProvider.overrideWithValue(_Account()),
      ],
    );
    GoRouter.of(tester.element(find.text('Sarah Louis')))
        .push(Routes.chat('c1'));
    await tester.pumpAndSettle();
    // The menu keeps only what the profile does not offer.
    await tester.tap(find.byTooltip('Plus d’options'));
    await tester.pumpAndSettle();
    expect(find.text('Effacer la discussion'), findsOneWidget);
    expect(find.text('Bloquer'), findsNothing);
    expect(find.byType(ListTile), findsNothing);
    await tester.tapAt(const Offset(10, 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sarah Louis').last);
    await tester.pumpAndSettle();
    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Photographe à Jacmel'), findsOneWidget);
    expect(find.text('Médias, documents et liens'), findsOneWidget);
    expect(find.text('Numéro de sécurité'), findsOneWidget);
    await tester.tap(find.byTooltip('Modifier le nom'));
    await tester.pumpAndSettle();
    expect(find.text('Visible par vous seulement'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Sasa');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(_Chats.renamed, 'Sasa');
    // Anyone's profile may be liked.
    await tester.tap(find.text('J’aime'));
    await tester.pumpAndSettle();
    expect(find.text('1 j’aime'), findsOneWidget);
    expect(find.text('Favori'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Bloquer'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Bloquer'), findsOneWidget);
  });
}
