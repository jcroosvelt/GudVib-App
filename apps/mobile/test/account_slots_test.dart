import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/auth/data/account_slots.dart';

import 'support/fakes.dart';

void main() {
  test('each account keeps its own session on the device', () async {
    final device = MemoryStore();
    // What an installation from before this had.
    device.values['gudvib.refresh'] = 'un';

    var session = SlotStore(device);
    expect(await session.read('gudvib.refresh'), 'un');
    await rememberAccount(device, 'ana', 'Ana');

    await useSlot(device, await freeSlot(device));
    session = SlotStore(device);
    expect(await session.read('gudvib.refresh'), isNull);
    await session.write('gudvib.refresh', 'deux');
    await rememberAccount(device, 'bo', 'Bo');
    expect(
      [for (final a in await deviceAccounts(device)) a.username],
      ['ana', 'bo'],
    );
    expect(device.values['gudvib.refresh'], 'un');

    // Signing one out leaves the other, ready to take over.
    final next = await forgetActiveAccount(device);
    expect(next!.username, 'ana');
    await useSlot(device, next.slot);
    expect(await SlotStore(device).read('gudvib.refresh'), 'un');
  });
}
