import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/groups/presentation/new_group_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class _Account implements AccountRepository {
  @override
  Future<List<Person>> search(String prefix) async => [
    if ('brunod'.startsWith(prefix))
      const Person(
        username: 'brunod',
        displayName: 'Bruno Demo',
        link: 'accepted',
      ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a group: members first, then its name', (tester) async {
    tester.view.physicalSize = const Size(390, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [accountRepositoryProvider.overrideWithValue(_Account())],
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NewGroupScreen(),
        ),
      ),
    );
    expect(find.byType(FloatingActionButton), findsNothing);
    // Private or public is chosen while creating.
    expect(find.text('Privé'), findsOneWidget);
    expect(find.text('Public'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Aucun contact trouvé.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '@brun');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('@brunod'));
    await tester.pump();
    expect(find.text('1 personne choisie'), findsOneWidget);
    await tester.tap(find.byTooltip('Suivant'));
    await tester.pumpAndSettle();
    expect(find.text('2 membres'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Plage');
    await tester.pump();
    expect(find.byTooltip('Créer un groupe'), findsOneWidget);
    // The system's back button returns to the members.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Suivant'), findsOneWidget);
  });
}
