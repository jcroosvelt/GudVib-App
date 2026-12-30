import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/auth/data/auth_repository.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Map<String, Object?> _session(int n, {Object? profile}) => {
  'accessToken': 'access-$n',
  'refreshToken': 'refresh-$n',
  'deviceId': 'device-1',
  'expiresIn': 900,
  'profile': profile,
  'suggestedName': 'Marie',
};

/// Google, signed in as whoever [current] names.
class _Accounts extends FakeGoogle {
  String current = 'marie';

  @override
  Future<String> idToken() async =>
      'h.${base64Url.encode(utf8.encode(jsonEncode({'sub': current})))}.s';
}

RemoteAuthRepository _repository(
  MemoryStore store,
  Future<http.Response> Function(http.Request) handler,
) => RemoteAuthRepository(
  api: ApiClient(MockClient(handler), Uri.parse('https://api.example.test')),
  google: FakeGoogle(),
  store: store,
  platform: 'android',
);

void main() {
  test('an account takes its device up again on a shared phone', () async {
    final store = MemoryStore();
    final google = _Accounts();
    final asked = <Object?>[];
    final repository = RemoteAuthRepository(
      api: ApiClient(
        MockClient((request) async {
          if (request.url.path != '/v1/auth/google') return _json({});
          final body = jsonDecode(request.body) as Map<String, Object?>;
          asked.add(body['deviceId']);
          final who = google.current;
          return _json({
            ..._session(1),
            'deviceId': 'device-$who',
            'deviceSecret': 'secret-$who',
            'hasPin': true,
          });
        }),
        Uri.parse('https://api.example.test'),
      ),
      google: google,
      store: store,
      platform: 'android',
    );
    for (final who in ['marie', 'jean', 'marie']) {
      google.current = who;
      await repository.signInWithGoogle();
      await repository.signOut();
    }
    // Marie again: her own registration, not the one Jean just used.
    expect(asked, [null, 'device-marie', 'device-marie']);

    // Keys lost: that registration is not offered any more.
    await repository.forgetDevice();
    await repository.signInWithGoogle();
    expect(asked.last, isNull);
  });

  test('keeps only the refresh token and device id', () async {
    final store = MemoryStore();
    final repository = _repository(store, (request) async {
      expect(request.url.path, '/v1/auth/google');
      expect(jsonDecode(request.body), {
        'idToken': 'google-id-token',
        'platform': 'android',
      });
      return _json(_session(1));
    });
    final session = await repository.signInWithGoogle();
    expect(session.account, isNull);
    expect(session.suggestedName, 'Marie');
    expect(store.values.values, ['refresh-1', 'device-1']);
  });

  test(
    'a new installation gives the account code, Google asked once',
    () async {
      final store = MemoryStore();
      final bodies = <Map<String, Object?>>[];
      final repository = _repository(store, (request) async {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        bodies.add(body);
        return body['pin'] == '1234'
            ? _json({..._session(1), 'deviceSecret': 's1', 'hasPin': true})
            : _json({
                'error': {'status': 403, 'code': 'pin_required'},
              }, 403);
      });
      await expectLater(
        repository.signInWithGoogle(),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.reason,
            'reason',
            AuthFailureReason.pinRequired,
          ),
        ),
      );
      final session = await repository.signInWithGoogle(pin: '1234');
      expect(session.needsPin, isFalse);
      expect(store.values['gudvib.device_secret'], 's1');
      await repository.signInWithGoogle(pin: '1234');
      expect(bodies.last['deviceSecret'], 's1');
    },
  );

  test('renews an expired access token once, then retries', () async {
    final store = MemoryStore()..values['gudvib.refresh'] = 'refresh-1';
    var rotations = 0;
    final repository = _repository(store, (request) async {
      if (request.url.path == '/v1/auth/refresh') {
        rotations++;
        return _json(_session(rotations + 1));
      }
      return request.headers['authorization'] == 'Bearer access-2'
          ? _json({'available': false, 'reason': 'taken'})
          : _json({}, 401);
    });
    expect(await repository.checkUsername('marie'), UsernameStatus.taken);
    expect(rotations, 1);
  });

  test('forgets a session the server no longer accepts', () async {
    final store = MemoryStore()..values['gudvib.refresh'] = 'old';
    final repository = _repository(store, (_) async => _json({}, 401));
    expect(await repository.restore(), isNull);
    expect(store.values, isEmpty);
  });

  test('keeps the session when the server is unreachable', () async {
    final store = MemoryStore()..values['gudvib.refresh'] = 'keep';
    final repository = _repository(
      store,
      (_) async => throw http.ClientException('offline'),
    );
    await expectLater(
      repository.restore(),
      throwsA(
        isA<AuthFailure>().having(
          (e) => e.reason,
          'reason',
          AuthFailureReason.offline,
        ),
      ),
    );
    expect(store.values['gudvib.refresh'], 'keep');
  });

  test('opens from the device without a network', () async {
    final store = MemoryStore();
    var down = false;
    Future<http.Response> server(http.Request request) async {
      if (down) throw http.ClientException('offline');
      return request.url.path == '/v1/auth/refresh'
          ? _json(
              _session(
                2,
                profile: {'username': 'marie', 'displayName': 'Marie'},
              ),
            )
          : _json({'items': <Object>[]});
    }

    store.values['gudvib.refresh'] = 'r';
    await _repository(store, server).restore();
    down = true;
    final repository = _repository(store, server);
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    container.listen(authProvider, (_, _) {});
    await pumpEventQueue();
    final state = container.read(authProvider);
    expect(state, isA<SignedIn>());
    expect((state as SignedIn).account.username, 'marie');
    expect(store.values['gudvib.refresh'], isNotNull);
  });

  test('the server can still end a session opened from the device', () async {
    final store = MemoryStore()
      ..values['gudvib.refresh'] = 'old'
      ..values['gudvib.profile'] = '{"username":"marie","displayName":"M"}';
    final repository = _repository(store, (_) async => _json({}, 401));
    var ended = false;
    repository.onSessionEnded = () => ended = true;
    expect((await repository.restore())?.account?.username, 'marie');
    await pumpEventQueue();
    expect(ended, isTrue);
    expect(store.values, isEmpty);
  });

  testWidgets('a build without configuration says so', (tester) async {
    await pumpApp(tester, signedIn: false);
    expect(
      find.text('La connexion n’est pas encore configurée dans cette version.'),
      findsOneWidget,
    );
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Continuer avec Google'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('signs in, chooses a username and signs out', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpApp(tester, demo: true);
    await tester.tap(find.text('Continuer avec Google'));
    await tester.pumpAndSettle();

    Future<void> type(String value) async {
      await tester.enterText(find.byType(TextField).first, value);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    FilledButton next() =>
        tester.widget(find.widgetWithText(FilledButton, 'Continuer'));

    await type('marie');
    expect(find.text('Ce pseudo est déjà pris.'), findsOneWidget);
    expect(next().onPressed, isNull);
    await type('1a');
    expect(find.textContaining('Pseudo non valide'), findsOneWidget);
    await type('nouveau.pseudo');
    expect(find.text('Ce pseudo est disponible.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Continuer'));
    await tester.pumpAndSettle();
    expect(find.text('Marie Dérilus'), findsOneWidget);

    await tester.tap(find.byTooltip('Ouvrir le menu'));
    await tester.pumpAndSettle();
    expect(find.text('@nouveau.pseudo'), findsOneWidget);
    // Signing out is at the foot of « Compte », under « Paramètres ».
    await tester.tap(find.widgetWithText(ListTile, 'Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Compte'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Se déconnecter'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Continuer avec Google'), findsOneWidget);
  });
}
