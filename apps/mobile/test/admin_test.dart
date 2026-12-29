// Administration: the screens, on the demo's figures.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/demo/demo_mode.dart';
import 'package:gudvib/features/admin/admin_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows the figures and opens each part', (tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [demoModeProvider.overrideWithValue(true)],
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AdminScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Comptes'), findsWidgets);
    for (final (door, shown) in [
      ('Signalements', '@promo509'),
      ('Canaux et groupes', 'Actu Haïti'),
      ('Premium, prix et codes', 'NOEL7K2QXM'),
      ('Annonces', 'Bienvenue sur GudVib'),
      ('Réglages et services', 'Inscriptions ouvertes'),
      ('Journal', 'Compte suspendu'),
    ]) {
      await tester.tap(find.text(door));
      await tester.pumpAndSettle();
      expect(find.text(shown), findsOneWidget, reason: door);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
  });
}
