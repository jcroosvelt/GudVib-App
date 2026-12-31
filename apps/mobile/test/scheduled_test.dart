import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/auth/data/auth_repository.dart';
import 'package:gudvib/features/auth/data/session_store.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/scheduled/scheduled.dart';
import 'package:gudvib/features/scheduled/scheduled_files.dart';

class _Store implements SessionStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  final now = DateTime(2027, 3, 10, 12);
  late MemoryScheduledFiles files;
  late ScheduledStore scheduled;
  late List<String> sent;

  setUp(() {
    files = MemoryScheduledFiles();
    scheduled = ScheduledStore(_Store(), files, 'moi');
    sent = [];
  });

  Future<bool> run({bool premium = true, Exception? fails}) async =>
      (await scheduled.run(
        now,
        premium: premium,
        send: (item, bytes) async {
          if (fails != null) throw fails;
          sent.add('${item.text}${bytes == null ? '' : ' ${bytes.length}'}');
        },
      )).done;

  Future<ScheduledSend> add(
    String text,
    DateTime at, {
    int every = 0,
    MediaDraft? media,
  }) => scheduled.add(
    ScheduledKind.chat,
    'chat',
    (at: at, everyDays: every),
    text: text,
    media: media,
  );

  test('leaves at its hour, once', () async {
    await add('tôt', now.subtract(const Duration(minutes: 1)));
    await add('tard', now.add(const Duration(hours: 1)));
    expect(await run(), isTrue);
    expect(await run(), isTrue);
    expect(sent, ['tôt']);
    expect((await scheduled.all()).single.text, 'tard');
  });

  test('a repeating one comes back at the same hour, after now', () async {
    await add('rappel', DateTime(2027, 3, 1, 8, 30), every: 3);
    await run();
    expect(sent, ['rappel']);
    expect((await scheduled.all()).single.at, DateTime(2027, 3, 13, 8, 30));
  });

  test('without a network it waits, and nothing is lost', () async {
    await add('attend', now);
    final offline = AuthFailure(AuthFailureReason.offline);
    expect(offline.unreachable, isTrue);
    expect(await run(fails: offline), isFalse);
    expect((await scheduled.all()).single.failed, isFalse);
    expect(await run(), isTrue);
    expect(sent, ['attend']);
  });

  test('refused, or repeating without Premium: kept and marked', () async {
    await add('refusé', now);
    await run(fails: AuthFailure(AuthFailureReason.server, 403));
    await add('répété', now, every: 1);
    await run(premium: false);
    expect(sent, isEmpty);
    expect((await scheduled.all()).map((s) => s.failed), [true, true]);
  });

  test('a photo is kept until it has left, then erased', () async {
    final item = await add(
      'photo',
      now,
      media: MediaDraft.file(Uint8List.fromList([1, 2, 3]), 'a.jpg'),
    );
    await run();
    expect(sent, ['photo 3']);
    expect(await files.read(item.id), isNull);
  });
}
