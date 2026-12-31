import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/app/app.dart';
import 'package:gudvib/core/config/app_config.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/demo/demo_mode.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'fakes.dart';

/// Starts the whole app with a fake HTTP transport (tests only).
Future<void> pumpApp(
  WidgetTester tester, {
  Locale locale = const Locale('fr'),
  Uri? apiBaseUrl,
  http.Client? client,
  bool demo = false,
  bool signedIn = true,
  List<Override> overrides = const [],
}) async {
  PackageInfo.setMockInitialValues(
    appName: 'GudVib',
    packageName: 'com.gudvib.app',
    version: '0.1.0',
    buildNumber: '1',
    buildSignature: '',
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiBaseUrlProvider.overrideWithValue(apiBaseUrl),
        demoModeProvider.overrideWithValue(demo),
        if (!demo && signedIn)
          authRepositoryProvider.overrideWithValue(SignedInRepository()),
        if (client != null) httpClientProvider.overrideWithValue(client),
        ...overrides,
      ],
      child: GudVibApp(locale: locale),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openAbout(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Ouvrir le menu'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('À propos de GudVib'),
    200,
    scrollable: find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(find.text('À propos de GudVib'));
  await tester.pumpAndSettle();
  // A long page: tall enough to build what is at its end.
  tester.view.physicalSize = Size(tester.view.physicalSize.width, 9000);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpAndSettle();
}
