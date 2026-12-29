import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

import 'package:gudvib/features/account/people_screen.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/contacts/presentation/my_contacts_screen.dart';

class _Chats extends ChatsController {
  @override
  ChatsState build() => ChatsState(
    loading: false,
    conversations: [
      Conversation(id: 'g1', isGroup: true, name: 'Famille Dorvil'),
    ],
  );
}

void main() {
  testWidgets('the search of the button that starts a conversation', (
    tester,
  ) async {
    final client = MockClient((request) async {
      final path = request.url.path;
      final body = path.endsWith('/auth/google')
          ? {'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd'}
          : path.endsWith('/users/lookup')
          ? {
              'items': [
                {'username': 'nadia', 'displayName': 'Nadia Dorvil'},
                {'username': 'paul', 'displayName': 'Paul Dorvil'},
              ],
            }
          : path.endsWith('/me/contacts')
          ? {
              'items': [
                {'username': 'nadia', 'displayName': 'Nadia Dorvil'},
              ],
            }
          : <String, Object>{};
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
          accountStoreProvider.overrideWithValue(MemoryStore()),
          chatsProvider.overrideWith(_Chats.new),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const MyContactsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dorvil');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    for (final title in ['Mes contacts', 'Mes groupes', 'Recherche globale']) {
      expect(find.text(title), findsOneWidget);
    }
    // A contact is not listed a second time among strangers.
    expect(find.text('Nadia Dorvil'), findsOneWidget);
    expect(find.text('Paul Dorvil'), findsOneWidget);
    expect(find.text('Famille Dorvil'), findsOneWidget);
  });

  testWidgets(
    'one search finds people, groups and channels, and sends a request',
    (tester) async {
      final asked = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        asked.add('${request.method} ${request.url}');
        final body = path.endsWith('/auth/google')
            ? {'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd'}
            : path.endsWith('/users/lookup')
            ? {
                'items': [
                  {'username': 'nadia', 'displayName': 'Nadia Dorvil'},
                ],
              }
            : path.endsWith('/discover')
            ? {
                'channels': [
                  {'id': 'c1', 'name': 'Dorvil Musique', 'subscribers': 84},
                ],
              }
            : <String, Object>{};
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
      final kept = MemoryStore();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(session),
            accountStoreProvider.overrideWithValue(kept),
            chatsProvider.overrideWith(_Chats.new),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const PeopleScreen(),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Dorvil');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Nadia Dorvil'), findsOneWidget);
      expect(find.text('Famille Dorvil'), findsOneWidget);
      expect(find.text('Dorvil Musique'), findsOneWidget);
      // What was typed to find a person never goes into a URL.
      expect(asked.where((a) => a.contains('users?')), isEmpty);

      await tester.tap(find.text('Nadia Dorvil'));
      await tester.pumpAndSettle();
      // A stranger cannot be written to: only asked.
      expect(find.text('Écrire'), findsNothing);
      await tester.tap(find.text('Envoyer une demande de connexion'));
      await tester.pumpAndSettle();
      expect(
        asked,
        contains(startsWith('PUT https://api.example/v1/me/contacts/nadia')),
      );
    },
  );
}
