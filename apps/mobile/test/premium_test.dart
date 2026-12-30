// Premium: what opens with it, and the payment page.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/demo/demo_mode.dart';
import 'package:gudvib/features/premium/premium.dart';
import 'package:gudvib/features/premium/subscription_screen.dart';
import 'package:gudvib/features/stories/data/status_models.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('a status stays a day, seven at most with Premium', () {
    StatusPost post(int days, Duration age) => StatusPost(
      id: 'a',
      author: 'b',
      at: DateTime.now().subtract(age),
      days: days,
    );
    expect(post(1, const Duration(hours: 25)).expired, isTrue);
    expect(post(3, const Duration(hours: 25)).expired, isFalse);
    expect(statusDays(30), 7);
    expect(statusDays('7'), 1);
    expect(StatusPost.fromJson(post(3, Duration.zero).toJson()).days, 3);
  });

  test('reads what the server says', () {
    final state = PremiumState.fromJson({
      'available': true,
      'plans': [
        {'code': 'mois', 'months': 1, 'amountUsdCents': 399},
        {'code': 'bad'},
      ],
      'until': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
      'contacts': ['marie'],
    });
    expect(state.active, isTrue);
    expect(state.plans.single.usdCents, 399);
    expect(state.contacts, {'marie'});
    expect(const PremiumState().active, isFalse);
  });

  testWidgets('offers the card first', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [demoModeProvider.overrideWithValue(true)],
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SubscriptionScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final card = tester.getTopLeft(find.text('Carte bancaire'));
    for (final wallet in ['MonCash', 'NatCash', 'Kashpaw']) {
      expect(tester.getTopLeft(find.text(wallet)).dy, greaterThan(card.dy));
    }
    expect(find.textContaining(RegExp(r'^Payer 3,99.\$$')), findsOneWidget);
    // The card stays in its place, and cannot be chosen.
    expect(find.text('Indisponible pour le moment'), findsOneWidget);
    ListTile tile(String name) => tester.widget<ListTile>(
      find.ancestor(of: find.text(name), matching: find.byType(ListTile)),
    );
    expect(tile('Carte bancaire').enabled, isFalse);
    expect(tile('MonCash').selected, isTrue);
  });
}
