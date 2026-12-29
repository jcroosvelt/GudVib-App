import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/contacts/presentation/my_contacts_screen.dart';
import 'package:gudvib/features/stories/presentation/status_audience_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

class _Chats extends ChatsController {
  @override
  ChatsState build() => ChatsState(
    loading: false,
    conversations: [
      Conversation(
        id: 'a',
        username: 'nadia',
        displayName: 'Nadia',
        contact: true,
      ),
      // They wrote, I never answered: not a contact for statuses.
      Conversation(id: 'b', username: 'paul', displayName: 'Paul'),
    ],
  );
}

void main() {
  testWidgets('a list of people is ticked among my contacts', (tester) async {
    final container = ProviderContainer(
      overrides: [
        chatsProvider.overrideWith(_Chats.new),
        accountStoreProvider.overrideWithValue(MemoryStore()),
        contactsProvider.overrideWith(
          (ref) async => [
            const Contact('paul', 'Paul'),
            const Contact('rose', 'Rose'),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: StatusAudienceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chats = container.read(chatsProvider.notifier);
    expect(chats.statusTargets(), ['a']);

    await tester.tap(find.text('Seulement…'));
    await tester.pumpAndSettle();
    // Each contact once, written to or not.
    for (final name in ['Nadia', 'Paul', 'Rose']) {
      expect(find.widgetWithText(CheckboxListTile, name), findsOneWidget);
    }
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Paul'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Rose'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('2 personnes choisies'), findsOneWidget);
    // Rose gets them once there is a conversation.
    expect(chats.statusTargets(), ['b']);

    await tester.tap(find.text('Mes contacts sauf…'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Nadia'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(chats.statusTargets(), isEmpty);
  });
}
