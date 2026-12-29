import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/admin/admin_entry.dart';
import 'package:gudvib/features/admin/admin_screen.dart';
import 'package:gudvib/features/admin/announcement_banner.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

/// A server answering as for an administrator, or not.
Future<(Widget, List<String>)> app(
  WidgetTester tester,
  Widget home, {
  bool admin = true,
}) async {
  tester.view.physicalSize = const Size(360, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final asked = <String>[];
  final client = MockClient((request) async {
    final path = request.url.path.replaceFirst('/v1/', '');
    asked.add('${request.method} $path');
    final Object body = switch (path) {
      'auth/google' || 'auth/refresh' => {
        'accessToken': 'a',
        'refreshToken': 'r',
        'deviceId': 'd',
        'hasPin': true,
        'profile': {'username': 'chef', 'displayName': 'Chef'},
      },
      'me' => {'admin': admin},
      'admin/overview' => {
        'accounts': 1234,
        'openReports': 1,
        'openSupport': 2,
        'latencyMs': 12,
        'fileBytes': 5242880,
        'signups': [
          {'day': '2026-12-28', 'n': 3},
        ],
        'platforms': [
          {'platform': 'android', 'n': 7},
        ],
      },
      'admin/users' => {
        'items': [
          {
            'id': 'u1',
            'status': 'active',
            'username': 'nadia',
            'displayName': 'Nadia',
            'admin': false,
            'devices': 1,
            'reports': 0,
          },
        ],
      },
      'announcements' => {
        'items': [
          {'id': 'n1', 'title': 'Fête', 'text': 'Bonne année', 'tone': 'party'},
        ],
      },
      _ => <String, Object?>{},
    };
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
  final store = MemoryStore()..values['gudvib.refresh'] = 'r';
  final session = RemoteAuthRepository(
    api: ApiClient(client, Uri.parse('https://api.example')),
    google: FakeGoogle(),
    store: store,
    platform: 'android',
  );
  return (
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(session),
        accountStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        // The session is restored first, as when the app starts.
        home: Consumer(
          builder: (context, ref, _) => ref.watch(authProvider) is SignedIn
              ? home
              : const SizedBox.shrink(),
        ),
      ),
    ),
    asked,
  );
}

void main() {
  testWidgets('the button shows for the administrator only', (tester) async {
    for (final admin in [true, false]) {
      final (widget, _) = await app(
        tester,
        const Scaffold(body: AdminEntry()),
        admin: admin,
      );
      await tester.pumpWidget(KeyedSubtree(key: UniqueKey(), child: widget));
      await tester.pumpAndSettle();
      expect(
        find.text('Administration'),
        admin ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('the cockpit counts, and suspending asks first', (tester) async {
    final (widget, asked) = await app(tester, const AdminScreen());
    await tester.pumpWidget(widget);
    await tester.pumpAndSettle();
    expect(find.text('1234'), findsOneWidget);
    expect(find.text('5.0 Mo'), findsOneWidget);
    expect(find.text('Quelques nuages'), findsOneWidget);

    await tester.ensureVisible(find.text('Chercher, suspendre, déconnecter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chercher, suspendre, déconnecter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    expect(asked, isNot(contains('POST admin/users/u1/suspend')));
    await tester.tap(find.widgetWithText(FilledButton, 'Suspendre').last);
    await tester.pumpAndSettle();
    expect(asked, contains('POST admin/users/u1/suspend'));
  });

  testWidgets('an announcement shows until it is hidden', (tester) async {
    final (widget, _) = await app(
      tester,
      const Scaffold(body: AnnouncementBanner()),
    );
    await tester.pumpWidget(widget);
    await tester.pumpAndSettle();
    expect(find.textContaining('Bonne année'), findsOneWidget);
    await tester.tap(find.byTooltip('Masquer l’annonce'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bonne année'), findsNothing);
  });
}
