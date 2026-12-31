import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/lock/app_lock.dart';
import 'package:gudvib/features/lock/biometrics.dart';
import 'package:gudvib/features/lock/lock_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

class _Finger implements Biometrics {
  var accepts = false;
  var asked = 0;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> confirm(String reason) async {
    asked++;
    return accepts;
  }

  var screenLock = true;

  @override
  Future<bool> hasScreenLock() async => screenLock;

  @override
  Future<bool> confirmOwner(String reason) async => accepts;
}

void main() {
  final finger = _Finger();
  final store = MemoryStore();

  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [
        lockStoreProvider.overrideWithValue(store),
        biometricsProvider.overrideWithValue(finger),
      ],
    );
    addTearDown(container.dispose);
    container.listen(lockProvider, (_, _) {});
    return container;
  }

  test('the PIN is checked, never stored, and guessing is slowed', () async {
    final lock = open().read(lockProvider.notifier);
    await lock.setPin('1357');
    expect(await store.read('gudvib.lock'), isNot(contains('1357')));
    expect(await lock.check('1357'), PinResult.ok);
    for (var i = 0; i < 5; i++) {
      expect(await lock.check('0000'), PinResult.wrong);
    }
    // Even the right one must wait, also after a restart.
    expect(await lock.check('1357'), PinResult.wait);
    final again = open();
    await Future<void>.delayed(Duration.zero);
    expect(again.read(lockProvider).locked, isTrue);
    expect(
      await again.read(lockProvider.notifier).unlock('1357'),
      PinResult.wait,
    );
  });

  test('a fingerprint or face opens too, unless switched off', () async {
    final first = open();
    await first.read(lockProvider.notifier).setPin('2468');
    final app = open();
    final lock = app.read(lockProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    expect(app.read(lockProvider).locked, isTrue);

    await lock.unlockWithBiometrics('');
    expect(app.read(lockProvider).locked, isTrue);
    finger.accepts = true;
    await lock.unlockWithBiometrics('');
    expect(app.read(lockProvider).locked, isFalse);

    await lock.setBiometric(false);
    lock.lock();
    await lock.unlockWithBiometrics('');
    expect(app.read(lockProvider).locked, isTrue);
  });

  testWidgets('a forgotten code is renewed with the phone lock, nothing lost', (
    tester,
  ) async {
    final phone = _Finger();
    final kept = MemoryStore();
    await kept.write('gudvib.messages', 'kept');
    final container = ProviderContainer(
      overrides: [
        lockStoreProvider.overrideWithValue(kept),
        biometricsProvider.overrideWithValue(phone),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(
      () => container.read(lockProvider.notifier).setPin('1111'),
    );
    container.read(lockProvider.notifier).lock();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LockScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tout effacer'), findsNothing);

    // Without a screen lock on the phone, it says what to do.
    phone.screenLock = false;
    await tester.tap(find.text('Code oublié ?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('activez d’abord'), findsOneWidget);

    phone
      ..screenLock = true
      ..accepts = true;
    await tester.tap(find.text('Code oublié ?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '2222');
    await tester.enterText(find.byType(TextField).at(1), '2222');
    await tester.runAsync(() async {
      await tester.tap(find.text('Enregistrer'));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(container.read(lockProvider).locked, isFalse);
    final check = container.read(lockProvider.notifier).check;
    expect(await tester.runAsync(() => check('2222')), PinResult.ok);
    expect(await kept.read('gudvib.messages'), 'kept');
  });

  testWidgets('the fingerprint is only asked with the application in front', (
    tester,
  ) async {
    final phone = _Finger();
    final container = ProviderContainer(
      overrides: [
        lockStoreProvider.overrideWithValue(MemoryStore()),
        biometricsProvider.overrideWithValue(phone),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(
      () => container.read(lockProvider.notifier).setPin('1111'),
    );
    container.read(lockProvider.notifier).lock();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LockScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(phone.asked, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(phone.asked, 1);
  });

  test('the code comes back only after the chosen time away', () async {
    final store = MemoryStore();
    ProviderContainer phone() {
      final container = ProviderContainer(
        overrides: [
          lockStoreProvider.overrideWithValue(store),
          biometricsProvider.overrideWithValue(finger),
        ],
      );
      addTearDown(container.dispose);
      container.listen(lockProvider, (_, _) {});
      return container;
    }

    Future<bool> startsLocked() async {
      final app = phone();
      await app.read(lockProvider.notifier).restored;
      return app.read(lockProvider).locked;
    }

    Future<void> awayFor(Duration time) async {
      final saved = jsonDecode((await store.read('gudvib.lock'))!) as Map;
      saved['left'] = DateTime.now().subtract(time).toIso8601String();
      await store.write('gudvib.lock', jsonEncode(saved));
    }

    final app = phone();
    final lock = app.read(lockProvider.notifier);
    await lock.restored;
    await lock.setPin('2468');
    // A minute by default: stepping out to pick a photo asks nothing.
    await lock.leave();
    await lock.comeBack();
    expect(app.read(lockProvider).locked, isFalse);
    // The phone closed the app meanwhile: the delay still holds.
    await lock.leave();
    expect(await startsLocked(), isFalse);
    await awayFor(const Duration(minutes: 2));
    expect(await startsLocked(), isTrue);

    await lock.setDelay(15);
    await awayFor(const Duration(minutes: 2));
    expect(await startsLocked(), isFalse);
    // A wrong try keeps the chosen delay.
    await lock.check('0000');
    final again = phone();
    await again.read(lockProvider.notifier).restored;
    expect(again.read(lockProvider).delay, 15);

    await lock.setDelay(0);
    await lock.leave();
    expect(app.read(lockProvider).locked, isTrue);
    expect(await startsLocked(), isTrue);
  });
}
