// The GudVib folders among the phone's files.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/media/data/media_shelf.dart';

void main() {
  late Directory phone;
  late Directory card;
  late Directory state;
  late MediaShelf shelf;
  final bytes = Uint8List.fromList([1, 2, 3, 4]);

  setUp(() async {
    phone = await Directory.systemTemp.createTemp('phone');
    card = await Directory.systemTemp.createTemp('card');
    state = await Directory.systemTemp.createTemp('state');
    shelf = MediaShelf(
      state: () async => state,
      roots: () async => [phone.path, card.path],
    );
  });

  tearDown(() async {
    for (final directory in [phone, card, state]) {
      await directory.delete(recursive: true);
    }
  });

  List<String> files(Directory root) => [
    for (final entry in root.listSync(recursive: true))
      if (entry is File) entry.path.split('GudVib/Media/').last,
  ]..sort();

  test('each kind has its folder, apart from what the gallery hides', () async {
    Future<void> put(
      String id,
      MediaKind kind, {
      String? name,
      bool sent = false,
      bool private = false,
    }) async => expect(
      await shelf.put(
        id,
        bytes,
        kind: kind,
        mime: kind == MediaKind.video ? 'video/mp4' : 'application/pdf',
        name: name,
        sent: sent,
        private: private,
      ),
      isTrue,
    );
    await put('a', MediaKind.document, name: 'Reçu: 1.pdf');
    await put('b', MediaKind.document, name: 'Reçu: 1.pdf');
    await put('c', MediaKind.video, name: 'clip.mp4', sent: true);
    await put('d', MediaKind.video, name: 'secret.mp4', private: true);
    expect(files(phone), [
      'GudVib Documents/.nomedia',
      'GudVib Documents/Reçu_ 1 (2).pdf',
      'GudVib Documents/Reçu_ 1.pdf',
      'GudVib Vidéos/Envoyés/.nomedia',
      'GudVib Vidéos/Envoyés/clip.mp4',
      'GudVib Vidéos/Privé/.nomedia',
      'GudVib Vidéos/Privé/secret.mp4',
    ]);
    expect(await shelf.read('a', size: 4), bytes);
    // Changed from the file manager: not taken for what was received.
    expect(await shelf.read('a', size: 5), isNull);
    expect(await shelf.mimeOf('a'), 'application/pdf');
    await shelf.remove('a');
    expect(await shelf.has('a'), isFalse);
    expect(await shelf.has('b'), isTrue);
  });

  test('a name from someone else stays in its folder', () async {
    await shelf.put(
      'x',
      bytes,
      kind: MediaKind.document,
      mime: 'text/plain',
      name: '../../../état.txt',
    );
    expect(files(phone), [
      'GudVib Documents/.nomedia',
      'GudVib Documents/état.txt',
    ]);
  });

  test('the folders move to the card and back', () async {
    await shelf.put('p', bytes, kind: MediaKind.photo, mime: 'image/jpeg');
    final before = files(phone);
    expect(await shelf.cardAvailable(), isTrue);
    await shelf.moveTo(card: true);
    expect(await shelf.onCard(), isTrue);
    expect(files(phone), isEmpty);
    expect(files(card), before);
    expect(await shelf.read('p'), bytes);
    await shelf.moveTo(card: false);
    expect(files(phone), before);
    // Forgetting an account leaves the person's files where they are.
    await shelf.wipe();
    expect(files(phone), before);
    expect(await shelf.has('p'), isFalse);
  });

  test('names tell the kind and the moment', () {
    expect(
      shelfName(MediaKind.photo, 'image/jpeg', DateTime(2026, 12, 30, 9, 5, 1)),
      'IMG-20261230-090501.jpg',
    );
    MediaRef ref(String mime, [String? name]) => MediaRef(
      id: 'i',
      key: '',
      mime: mime,
      size: 1,
      width: 0,
      height: 0,
      name: name,
    );
    expect(kindOf(ref('image/jpeg')), MediaKind.photo);
    expect(kindOf(ref('video/mp4')), MediaKind.video);
    expect(kindOf(ref('image/jpeg', 'scan.jpg')), MediaKind.document);
    expect(kindOf(ref('audio/mpeg', 'chant.mp3')), MediaKind.audio);
  });
}
