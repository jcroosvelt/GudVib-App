// Every page on a small phone with large text: nothing may overflow.
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gudvib/app/router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

const _pages = [
  Routes.chats,
  Routes.groups,
  Routes.stories,
  Routes.calls,
  Routes.about,
  Routes.profile,
  Routes.editProfile,
  Routes.privacy,
  Routes.contacts,
  Routes.people,
  Routes.devices,
  Routes.security,
  Routes.storage,
  Routes.statusAudience,
  Routes.favorites,
  Routes.newGroup,
  Routes.notifications,
  Routes.help,
  Routes.subscription,
  Routes.backup,
  Routes.myData,
  Routes.newCall,
  '/nothing-here',
];

void main() {
  // Demonstration data fills the pages with the longest content.
  for (final locale in ['fr', 'es', 'pt', 'en']) {
    testWidgets('fits a small phone ($locale)', (tester) async {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final problems = <String>{};
      void look(String page) {
        for (var e = tester.takeException(); e != null;) {
          problems.add('$page: ${'$e'.split('\n').first}');
          e = tester.takeException();
        }
      }

      await pumpApp(tester, locale: Locale(locale), demo: true);
      look('start');
      for (final page in _pages) {
        GoRouter.of(tester.element(find.byType(Scaffold).first)).go(page);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          look(page);
        }
      }
      expect(problems, isEmpty);
    });
  }
}
