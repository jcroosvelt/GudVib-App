import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/notifications/background_row.dart';
import 'package:gudvib/features/notifications/data/battery.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class _Phone extends BatterySaving {
  var asked = 0;

  @override
  Future<bool?> free() async => false;

  @override
  Future<void> ask() async => asked++;
}

Widget _alone(Widget? row) => row ?? const SizedBox();

void main() {
  testWidgets('a phone that may sleep is said, and asked to stay awake', (
    tester,
  ) async {
    final phone = _Phone();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [batterySavingProvider.overrideWithValue(phone)],
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: BackgroundRow(builder: _alone)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Maintenir l’application active'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    expect(phone.asked, 1);
  });
}
