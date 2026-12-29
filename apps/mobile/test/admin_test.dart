import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The demonstration signs in as an administrator, with invented figures.
Future<void> _demo(WidgetTester tester) async {
  _phone(tester);
  await pumpApp(tester, demo: true, signedIn: false);
  await tester.tap(find.text('Continuer avec Google'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, 'alexdemo');
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continuer'));
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, String door) async {
  await tester.tap(find.byTooltip('Administration'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.widgetWithText(ListTile, door),
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, door));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the administrator has a button, in the header and the menu', (
    tester,
  ) async {
    await _demo(tester);
    expect(find.byTooltip('Administration'), findsOneWidget);
    await tester.tap(find.byTooltip('Ouvrir le menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Administration'));
    await tester.pumpAndSettle();
    expect(find.text('3 demandes vous attendent'), findsOneWidget);
    expect(find.text('1284'), findsOneWidget);
  });

  testWidgets('an account is suspended after a confirmation', (tester) async {
    await _demo(tester);
    await _open(tester, 'Comptes');
    await tester.enterText(find.byType(TextField), 'jean');
    await tester.pumpAndSettle();
    expect(find.text('Marie Joseph'), findsNothing);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();
    expect(find.text('Suspendu'), findsOneWidget);
  });

  testWidgets('a new announcement shows above the discussions', (tester) async {
    await _demo(tester);
    expect(find.text('Bonne année !'), findsOneWidget);
    await _open(tester, 'Annonces');
    await tester.tap(find.text('Nouvelle annonce'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Maintenance');
    await tester.enterText(find.byType(TextField).at(1), 'Ce soir à 22 h.');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Publier pour tout le monde'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publier pour tout le monde'));
    await tester.pumpAndSettle();
    expect(find.text('Maintenance'), findsOneWidget);
    // Back to the discussions.
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    expect(find.text('Maintenance'), findsOneWidget);
    await tester.tap(find.byTooltip('Ignorer'));
    await tester.pumpAndSettle();
    expect(find.text('Maintenance'), findsNothing);
  });

  testWidgets('every page of the administration opens on a small phone', (
    tester,
  ) async {
    await _demo(tester);
    tester.view.physicalSize = const Size(320, 640);
    for (final door in const [
      'Signalements',
      'Canaux',
      'Demandes d’aide',
      'Réglages du service',
      'Journal',
    ]) {
      await _open(tester, door);
      expect(tester.takeException(), isNull, reason: door);
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('nobody else sees the button', (tester) async {
    _phone(tester);
    final client = MockClient(
      (request) async => request.url.path.endsWith('/me/role')
          ? http.Response(jsonEncode({'admin': false}), 200)
          : http.Response('{"items":[]}', 200),
    );
    await pumpApp(
      tester,
      apiBaseUrl: Uri.parse('https://api.test'),
      client: client,
    );
    expect(find.byTooltip('Administration'), findsNothing);
    await tester.tap(find.byTooltip('Ouvrir le menu'));
    await tester.pumpAndSettle();
    expect(find.text('Administration'), findsNothing);
  });
}
