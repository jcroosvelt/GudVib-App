import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/lock/app_lock.dart';

import 'support/fakes.dart';

void main() {
  test('the PIN is checked, never stored, and guessing is slowed', () async {
    final store = MemoryStore();
    ProviderContainer open() {
      final container = ProviderContainer(
        overrides: [lockStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      container.listen(lockProvider, (_, _) {});
      return container;
    }

    final lock = open().read(lockProvider.notifier);
    await lock.setPin('135790');
    expect(await store.read('gudvib.lock'), isNot(contains('135790')));
    expect(await lock.check('135790'), PinResult.ok);
    for (var i = 0; i < 5; i++) {
      expect(await lock.check('000000'), PinResult.wrong);
    }
    // Even the right one must wait, also after a restart.
    expect(await lock.check('135790'), PinResult.wait);
    final again = open();
    await Future<void>.delayed(Duration.zero);
    expect(again.read(lockProvider).locked, isTrue);
    expect(
      await again.read(lockProvider.notifier).unlock('135790'),
      PinResult.wait,
    );
  });
}
