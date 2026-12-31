// The official accounts, on the demo: among the conversations and statuses.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/demo/demo_mode.dart';
import 'package:gudvib/features/channels/channels_repository.dart';
import 'package:gudvib/features/channels/channels_screens.dart';
import 'package:gudvib/features/official/official.dart';
import 'package:gudvib/features/official/official_statuses.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget home) => ProviderScope(
  overrides: [demoModeProvider.overrideWithValue(true)],
  child: MaterialApp(
    locale: const Locale('fr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

void main() {
  test('statuses go by account, and are unseen until all were', () async {
    final statuses = await ProviderContainer(
      overrides: [demoModeProvider.overrideWithValue(true)],
    ).read(channelsRepositoryProvider)!.statuses();
    final [team, ads] = officialStories(statuses, {'s2'});
    expect((team.kind, team.unseen), (officialTeam, true));
    expect((ads.kind, ads.unseen), (officialAds, false));
    expect(officialStories(const [], const {}), isEmpty);
  });

  testWidgets('the advertising conversation says what it is', (tester) async {
    await tester.pumpWidget(_app(const ChannelScreen('official-ads')));
    await tester.pumpAndSettle();
    expect(find.text('Annonces'), findsOneWidget);
    expect(find.textContaining('Publicité'), findsWidgets);
    // No page of its own: it can only be silenced.
    expect(find.byIcon(Icons.info_outline), findsNothing);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
  });

  testWidgets('an official account reads with the latest at the bottom', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const ChannelScreen('official-team')));
    await tester.pumpAndSettle();
    final welcome = find.textContaining('Bienvenue sur GudVib');
    final posts = find.byType(ListView);
    expect(tester.widget<ListView>(posts).reverse, isTrue);
    expect(
      tester.getTopLeft(welcome).dy,
      lessThan(tester.getBottomLeft(posts).dy - 100),
    );
  });
}
