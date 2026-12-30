import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

void main() {
  testWidgets('has exactly the four tabs of the specification, in order', (
    tester,
  ) async {
    await pumpApp(tester);
    final labels = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((destination) => destination.label);
    expect(labels, ['Discussions', 'Espaces', 'Statuts', 'Appels']);
  });

  testWidgets('each tab shows its own screen', (tester) async {
    await pumpApp(tester);
    expect(find.text('Aucune discussion'), findsOneWidget);
    for (final (tab, title) in [
      ('Espaces', 'Aucun groupe'),
      ('Statuts', 'Aucun statut'),
      ('Appels', 'Aucun appel'),
      ('Discussions', 'Aucune discussion'),
    ]) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('side menu follows the mock-up; only what exists is enabled', (
    tester,
  ) async {
    // Tall surface so the lazy list builds every entry.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Ouvrir le menu'));
    await tester.pumpAndSettle();

    final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    // What one sets is under « Paramètres »; all of it is usable.
    expect(tiles.skip(1).map((tile) => (tile.title! as Text).data), [
      'Paramètres',
      'Appareils connectés',
      'Inviter une personne',
      'Abonnement',
      'Aide & Support',
      'À propos de GudVib',
      'Changer de compte',
    ]);
    expect(tiles.every((tile) => tile.onTap != null), isTrue);

    await tester.tap(find.widgetWithText(ListTile, 'Paramètres'));
    await tester.pumpAndSettle();
    final settings = tester.widgetList<ListTile>(find.byType(ListTile));
    expect(settings.map((tile) => (tile.title! as Text).data), [
      'Compte',
      'Confidentialité et sécurité',
      'Notifications',
      'Discussions',
      'Apparence',
      'Langue',
      'Stockage',
      'Accessibilité',
    ]);
  });

  testWidgets('is translated to English', (tester) async {
    await pumpApp(tester, locale: const Locale('en'));
    expect(find.text('No chats yet'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Calls'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('meets accessibility guidelines (${brightness.name})', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      await pumpApp(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }

  testWidgets('does not overflow with very large text on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
  });
}
