import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/presentation/encryption_notice.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('explains encryption and its limits', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: EncryptionNotice('Jean')),
      ),
    );
    await tester.tap(find.textContaining('Seuls vous et Jean'));
    await tester.pumpAndSettle();
    expect(find.text('Qu’est-ce que cela veut dire ?'), findsOneWidget);
    expect(find.text('Ce que cela ne protège pas'), findsOneWidget);
  });
}
