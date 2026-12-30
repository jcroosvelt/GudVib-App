import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gudvib/core/device/share_bridge.dart';
import 'package:gudvib/features/share/share_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('what is shared waits for a chosen conversation', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ShareScreen(SharedIn(text: 'https://exemple.test/page')),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Envoyer à'), findsOneWidget);
    expect(find.text('https://exemple.test/page'), findsOneWidget);
    // Nothing can leave before someone is chosen.
    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
