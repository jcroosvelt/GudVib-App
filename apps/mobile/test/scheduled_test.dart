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

  Future<bool> hand({Exception? fails, DateTime? at}) async =>
      (await scheduled.hand((item, bytes) async {
        if (fails != null) throw fails;
        sent.add('${item.text}${bytes.map((b) => ' ${b.length}').join()}');
      }, now: at ?? now)).done;

  Future<ScheduledSend> add(
    String text,
    DateTime at, {
    int every = 0,
    List<MediaDraft> media = const [],
  }) => scheduled.add(
    ScheduledKind.chat,
    'chat',
    (at: at, everyDays: every),
    text: text,
    media: media,
  );

  test('is handed to the server at once, and only once', () async {
    await add('tard', now.add(const Duration(hours: 1)));
    expect(await hand(), isTrue);
    expect(await hand(), isTrue);
    expect(sent, ['tard']);
    expect((await scheduled.all()).single.handed, isTrue);
    // Once its hour is past, it has left and is forgotten here.
    await hand(at: now.add(const Duration(hours: 2)));
    expect(await scheduled.all(), isEmpty);
  });

  test('a repeating one stays, and shows its next hour', () async {
    final item = await add('rappel', DateTime(2027, 3, 1, 8, 30), every: 3);
    await hand();
    await hand();
    expect((await scheduled.all()).single.handed, isTrue);
    expect(item.nextFrom(now), DateTime(2027, 3, 13, 8, 30));
  });

  test('without a network it waits, and nothing is lost', () async {
    await add('attend', now);
    final offline = AuthFailure(AuthFailureReason.offline);
    expect(offline.unreachable, isTrue);
    expect(await hand(fails: offline), isFalse);
    expect((await scheduled.all()).single.failed, isFalse);
    expect(await hand(), isTrue);
    expect(sent, ['attend']);
  });

  test('refused: kept and marked', () async {
    await add('refusé', now);
    await hand(fails: AuthFailure(AuthFailureReason.server, 403));
    expect(sent, isEmpty);
    expect((await scheduled.all()).single.failed, isTrue);
  });

  test('three files at most, erased once the server has them', () async {
    final photo = MediaDraft.file(Uint8List.fromList([1, 2, 3]), 'a.jpg');
    final item = await add('photos', now, media: [photo, photo, photo, photo]);
    expect(item.files, hasLength(maxScheduledFiles));
    await hand();
    expect(sent, ['photos 3 3 3']);
    expect(await files.read('${item.id}-0'), isNull);
  });
}
