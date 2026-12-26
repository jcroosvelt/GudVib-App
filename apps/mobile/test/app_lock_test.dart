import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/lock/app_lock.dart';
import 'package:gudvib/features/lock/biometrics.dart';

import 'support/fakes.dart';

class _Finger implements Biometrics {
  var accepts = false;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> confirm(String reason) async => accepts;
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
}
