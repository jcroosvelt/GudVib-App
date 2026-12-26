import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

const _banner = 'Mode démo : contenu fictif, rien n’est envoyé';

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('a normal build shows no fictitious content', (tester) async {
    await pumpApp(tester);
    expect(find.text(_banner), findsNothing);
    expect(find.text('Marie Dérilus'), findsNothing);
  });

  testWidgets('searches, opens a chat and adds a typed message', (
    tester,
  ) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    expect(find.text(_banner), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'david');
    await tester.pumpAndSettle();
    expect(find.text('Marie Dérilus'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Marie Dérilus'));
    await tester.pumpAndSettle();
    expect(find.text(_banner), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Bonsoir');
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(find.text('Bonsoir'), findsOneWidget);
  });

  testWidgets('every tab and menu screen lays out on a phone', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    for (final tab in ['Groupes', 'Statuts', 'Appels', 'Discussions']) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    for (final entry in ['Mon profil', 'Paramètres']) {
      await tester.tap(find.byTooltip('Ouvrir le menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, entry));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: entry);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
  });
}
