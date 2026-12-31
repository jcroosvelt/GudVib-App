import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/config/app_config.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/pump.dart';

final _api = Uri.parse('https://api.example.test');

String _body({required bool supported, required bool update}) =>
    '{"supported":$supported,"updateAvailable":$update,'
    '"minimumVersion":"0.1.0","latestVersion":"0.1.0"}';

void main() {
  testWidgets('asks the versioned compatibility route', (tester) async {
    late Uri requested;
    await pumpApp(
      tester,
      apiBaseUrl: _api,
      client: MockClient((request) async {
        requested = request.url;
        return http.Response(_body(supported: true, update: false), 200);
      }),
    );
    await openAbout(tester);
    expect(requested.path, '/v1/meta/compatibility');
    expect(requested.queryParameters, {
      'platform': 'android',
      'version': '0.1.0',
    });
    expect(find.text('Connecté. Votre version est à jour.'), findsOneWidget);
    expect(find.text('0.1.0'), findsOneWidget);
  });

  for (final (name, response, message) in [
    (
      'update available',
      http.Response(_body(supported: true, update: true), 200),
      'Connecté. Une mise à jour est disponible.',
    ),
    (
      'update required',
      http.Response(_body(supported: false, update: true), 200),
      "Mise à jour obligatoire : cette version n'est plus prise en charge.",
    ),
    (
      'server error',
      http.Response('{}', 500),
      'Une erreur est survenue. Réessayez.',
    ),
    (
      'unreadable answer',
      http.Response('<html>', 200),
      'Une erreur est survenue. Réessayez.',
    ),
    (
      'unexpected answer',
      http.Response('{}', 200),
      'Une erreur est survenue. Réessayez.',
    ),
  ]) {
    testWidgets('shows the $name state', (tester) async {
      await pumpApp(
        tester,
        apiBaseUrl: _api,
        client: MockClient((_) async => response),
      );
      await openAbout(tester);
      expect(find.text(message), findsOneWidget);
    });
  }

  testWidgets('shows offline state and recovers with retry', (tester) async {
    var online = false;
    await pumpApp(
      tester,
      apiBaseUrl: _api,
      client: MockClient((_) async {
        if (!online) throw http.ClientException('no network');
        return http.Response(_body(supported: true, update: false), 200);
      }),
    );
    await openAbout(tester);
    expect(
      find.text(
        'Impossible de se connecter. Vérifiez votre connexion Internet.',
      ),
      findsOneWidget,
    );

    online = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Connecté. Votre version est à jour.'), findsOneWidget);
    expect(find.text('Réessayer'), findsNothing);
  });

  testWidgets('says so when no server is configured', (tester) async {
    await pumpApp(tester);
    await openAbout(tester);
    expect(
      find.text('Cette version de GudVib ne peut pas se connecter.'),
      findsOneWidget,
    );
  });

  test('release builds only accept HTTPS servers', () {
    expect(parseApiBaseUrl('http://api.example.test', release: true), isNull);
    expect(parseApiBaseUrl('http://10.0.2.2:3000', release: false), isNotNull);
    expect(
      parseApiBaseUrl('https://api.example.test', release: true),
      isNotNull,
    );
    expect(parseApiBaseUrl('ftp://api.example.test', release: false), isNull);
    expect(parseApiBaseUrl('', release: false), isNull);
  });
}
