import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/channels/adult.dart';
import 'package:gudvib/features/channels/channels_screens.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

void main() {
  test('eighteen is counted to the day', () {
    final today = DateTime(2026, 12, 30);
    expect(isAdultBirth(DateTime(2008, 12, 30), today), isTrue);
    expect(isAdultBirth(DateTime(2008, 12, 31), today), isFalse);
  });

  for (final (birth, inside) in [('1990-05-01', true), ('2015-05-01', false)]) {
    testWidgets('an adult place asks before showing anything ($birth)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final asked = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        asked.add(path);
        final body = path.endsWith('/auth/google')
            ? {'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd'}
            : path.endsWith('/details')
            ? {'birthDate': birth}
            : path.endsWith('/posts')
            ? {
                'posts': [
                  {
                    'id': 'p1',
                    'text': 'Entre adultes',
                    'publishAt': '2026-12-29T10:00:00Z',
                    'reactions': <Object>[],
                  },
                ],
                'more': false,
              }
            : {
                'id': 'c1',
                'handle': 'nuit',
                'name': 'La nuit',
                'adult': true,
                'subscribers': 3,
                'role': 'subscriber',
              };
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final session = RemoteAuthRepository(
        api: ApiClient(client, Uri.parse('https://api.example')),
        google: FakeGoogle(),
        store: MemoryStore(),
        platform: 'android',
      );
      await session.signInWithGoogle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(session),
            accountRepositoryProvider.overrideWithValue(
              RemoteAccountRepository(session),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: ChannelScreen('c1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Contenu pour adultes'), findsOneWidget);
      expect(find.text('Entre adultes'), findsNothing);
      // Nothing is even asked for before entering.
      expect(asked.where((p) => p.endsWith('/posts')), isEmpty);
      await tester.tap(find.text('Entrer'));
      await tester.pumpAndSettle();
      expect(
        find.text('Entre adultes'),
        inside ? findsOneWidget : findsNothing,
      );
      if (!inside) expect(find.text('Réservé aux adultes.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a picture stays blurred until touched', (tester) async {
    var seen = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: Center(
            child: Veiled(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => seen++,
                child: const SizedBox(width: 200, height: 200),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Toucher pour voir'), findsOneWidget);
    // The first touch only lifts the veil.
    await tester.tap(find.text('Toucher pour voir'));
    await tester.pumpAndSettle();
    expect(seen, 0);
    expect(find.text('Toucher pour voir'), findsNothing);
    await tester.tapAt(tester.getCenter(find.byType(Scaffold)));
    expect(seen, 1);
  });
}
