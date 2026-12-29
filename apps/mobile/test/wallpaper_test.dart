import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/widgets/wallpaper.dart';
import 'package:gudvib/features/settings/preferences.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a conversation keeps its own background, others follow all', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = container.read(preferencesProvider.notifier);
    // Not awaited: there is no storage channel to answer in a widget test.
    prefs.change(
      const Preferences(wallpaper: 'dark', chatWallpapers: {'own': 'light'}),
    );

    Future<Color?> background(String chat) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: Wallpaper(chat: chat, child: const SizedBox()),
          ),
        ),
      );
      await tester.pump();
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(Wallpaper),
          matching: find.byType(DecoratedBox),
        ),
      );
      return (box.decoration as BoxDecoration).color;
    }

    expect(await background('other'), const Color(0xFF121214));
    expect(await background('own'), Colors.white);

    // Nothing chosen: white, even when the application is dark.
    prefs.change(const Preferences());
    expect(await background('new'), Colors.white);
  });
}
