// Targets big enough to touch, named for screen readers, readable text.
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
  Routes.settings,
  Routes.privacy,
  Routes.myData,
  Routes.backup,
  Routes.devices,
  Routes.security,
  Routes.storage,
  Routes.people,
  Routes.newGroup,
];

/// Past the sign-in screens, which would otherwise stand for every page.
Future<void> _enter(WidgetTester tester) async {
  await tester.tap(find.text('Continuer avec Google'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, 'alexdemo');
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Continuer'));
  await tester.pumpAndSettle();
}

void main() {
  for (final mode in Brightness.values) {
    testWidgets('pages are usable by everyone (${mode.name})', (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.platformBrightnessTestValue = mode;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, demo: true);
      await _enter(tester);
      final problems = <String>[];
      for (final page in _pages) {
        GoRouter.of(tester.element(find.byType(Scaffold).first)).go(page);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        for (final (name, guideline) in [
          ('touch', androidTapTargetGuideline),
          ('label', labeledTapTargetGuideline),
          ('contrast', textContrastGuideline),
        ]) {
          final result = await guideline.evaluate(tester);
          if (!result.passed) {
            problems.add(
              '$page $name: ${result.reason!.split('\n').take(3).join(' | ')}',
            );
          }
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
      semantics.dispose();
    });
  }

  testWidgets('pages fit a small phone with very large text', (tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final problems = <String>{};
    await pumpApp(tester, demo: true);
    await _enter(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    for (final page in _pages) {
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(page);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        for (var e = tester.takeException(); e != null;) {
          problems.add('$page: ${'$e'.split('\n').first}');
          e = tester.takeException();
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
