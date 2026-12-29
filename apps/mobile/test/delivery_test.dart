// The keys are used by one at a time: the open application, or the job run
// while it is closed.
import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/delivery/delivery.dart';
import 'package:gudvib/features/delivery/gate_io.dart';

import 'support/fakes.dart';

void main() {
  setUp(() {
    IsolateNameServer.removePortNameMapping('gudvib.app');
    IsolateNameServer.removePortNameMapping('gudvib.job');
    deliverFromApp = null;
  });

  test('a job does the work when the application is closed', () async {
    var ran = 0;
    expect(await runAsJob((_) async => ++ran > 0), isTrue);
    expect(ran, 1);
    // It let go of the keys: the next one may work.
    expect(await runAsJob((_) async => ++ran > 0), isTrue);
    expect(ran, 2);
  });

  test('the open application does the work itself', () async {
    await claimForApp();
    var asked = 0;
    deliverFromApp = () async => ++asked > 0;
    var ran = false;
    expect(await runAsJob((_) async => ran = true), isTrue);
    expect(asked, 1);
    expect(ran, isFalse);
  });

  test('the application asks a job to stop, and waits for it', () async {
    final started = Completer<void>();
    var stopped = false;
    final job = runAsJob((mustStop) async {
      started.complete();
      while (!mustStop()) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      stopped = true;
      return false;
    });
    await started.future;
    await claimForApp();
    expect(stopped, isTrue);
    expect(await job, isFalse);
  });

  test('a second job leaves the first one work', () async {
    final release = Completer<void>();
    final started = Completer<void>();
    final first = runAsJob((_) async {
      started.complete();
      await release.future;
      return true;
    });
    await started.future;
    var ran = false;
    expect(await runAsJob((_) async => ran = true), isFalse);
    expect(ran, isFalse);
    release.complete();
    expect(await first, isTrue);
  });

  test('a call found while closed rings once when opened', () async {
    final store = MemoryStore();
    await keepRinging(store, 'me', [
      (chatId: 'c', id: 'i', key: 'k', video: true),
    ]);
    expect(await takeKeptRinging(store, 'me'), [
      (chatId: 'c', id: 'i', key: 'k', video: true),
    ]);
    expect(await takeKeptRinging(store, 'me'), isEmpty);
  });
}
