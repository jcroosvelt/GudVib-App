import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/presentation/emoji_panel.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('every family, without a search field', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final all = await tester.runAsync(
      () => container.read(emojiLibraryProvider.future),
    );
    // The whole of Unicode, not a choice of a few.
    expect(all!.length, greaterThan(1800));

    String? picked;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: EmojiPanel(onPick: (e) => picked = e)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('😀'), findsOneWidget);
    await tester.tap(find.byTooltip('Drapeaux'));
    await tester.pumpAndSettle();
    expect(find.text('😀'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await tester.scrollUntilVisible(find.text('🇭🇹'), 200);
    await tester.tap(find.text('🇭🇹'));
    expect(picked, '🇭🇹');
    // It is then among the recent ones.
    await tester.tap(find.byTooltip('Récents'));
    await tester.pumpAndSettle();
    expect(find.text('🇭🇹'), findsOneWidget);
  });
}
