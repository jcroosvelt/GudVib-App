import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/auth/data/auth_repository.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _enter(WidgetTester tester) async {
  await tester.tap(find.text('Continuer avec Google'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, 'alexdemo');
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continuer'));
  await tester.pumpAndSettle();
}

Future<void> _menu(WidgetTester tester, String entry) async {
  await tester.tap(find.byTooltip('Ouvrir le menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, entry));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a privacy switch keeps its new value', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true, signedIn: false);
    await _enter(tester);
    await _menu(tester, 'Confidentialité');
    final receipts = find.widgetWithText(SwitchListTile, 'Accusés de lecture');
    await tester.scrollUntilVisible(
      receipts,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.widget<SwitchListTile>(receipts).value, isFalse);
    await tester.tap(receipts);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(receipts).value, isTrue);
  });

  testWidgets('a saved profile shows in the menu', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true, signedIn: false);
    await _enter(tester);
    await _menu(tester, 'Paramètres');
    await tester.tap(find.text('Compte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Nouveau Nom');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ouvrir le menu'));
    await tester.pumpAndSettle();
    expect(find.text('Nouveau Nom'), findsOneWidget);
  });

  testWidgets('finds someone by username and blocks them', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true, signedIn: false);
    await _enter(tester);
    await tester.tap(find.byTooltip('Nouveau message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter par pseudo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'jea');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jean Baptiste'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquer'));
    await tester.pumpAndSettle();
    expect(find.text('Jean Baptiste'), findsNothing);
    expect(find.text('Aucun contact trouvé.'), findsOneWidget);
  });

  test('the server is asked to save a setting, and its answer kept', () async {
    final sent = <String>[];
    final client = MockClient((request) async {
      sent.add('${request.method} ${request.url.path} ${request.body}');
      if (request.url.path.endsWith('auth/google')) {
        return http.Response(
          jsonEncode({
            'accessToken': 'a',
            'refreshToken': 'r',
            'deviceId': 'd',
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'readReceipts': true}), 200);
    });
    final session = RemoteAuthRepository(
      api: ApiClient(client, Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: MemoryStore(),
      platform: 'android',
    );
    await session.signInWithGoogle();
    final privacy = await RemoteAccountRepository(session)
        .setPrivacy('readReceipts', true);
    expect(privacy.enabled('readReceipts'), isTrue);
    expect(sent.last, 'PATCH /v1/me/privacy {"readReceipts":true}');
  });

  test('a refused username change is explained', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('auth/google')) {
        return http.Response(
          jsonEncode({
            'accessToken': 'a',
            'refreshToken': 'r',
            'deviceId': 'd',
          }),
          200,
        );
      }
      return http.Response('{}', 429);
    });
    final session = RemoteAuthRepository(
      api: ApiClient(client, Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: MemoryStore(),
      platform: 'android',
    );
    await session.signInWithGoogle();
    await expectLater(
      RemoteAccountRepository(session)
          .updateProfile(displayName: 'A', username: 'autre', bio: ''),
      throwsA(
        isA<AuthFailure>().having(
          (f) => f.reason,
          'reason',
          AuthFailureReason.tooManyRequests,
        ),
      ),
    );
  });
}
