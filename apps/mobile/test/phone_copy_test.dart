// The copy in a folder of the phone: what stays when the application is
// removed. The folder here is in memory, and sealed as Android seals it.
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/backup/data/phone_copy.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/keys/device_keys.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/media/data/media_shelf.dart';

import 'support/fake_relay.dart';
import 'support/fakes.dart';

const _library = '../../packages/crypto/target/release/libgudvib_crypto.so';
final _file = Uint8List.fromList(List.generate(5000, (i) => (i * 7) % 251));

class _Folder implements CopyFolder {
  bool old = false;

  @override
  Future<bool> hasOld() async => old;

  final files = <String, Uint8List>{};
  String? chosen;
  final _cipher = AesGcm.with256bits();

  @override
  Future<String?> name() async => chosen;
  @override
  Future<String?> pick() async => chosen = 'GudVib';
  @override
  Future<List<String>> list() async => files.keys.toList();
  @override
  Future<Uint8List?> read(String name, Uint8List key, String about) async {
    final sealed = files[name];
    if (sealed == null) return null;
    final box = SecretBox.fromConcatenation(
      sealed,
      nonceLength: 12,
      macLength: 16,
    );
    return Uint8List.fromList(
      await _cipher.decrypt(
        box,
        secretKey: SecretKey(key),
        aad: about.codeUnits,
      ),
    );
  }

  @override
  Future<void> write(
    String name,
    Uint8List bytes,
    Uint8List key,
    String about,
  ) async => files[name] = (await _cipher.encrypt(
    bytes,
    secretKey: SecretKey(key),
    aad: about.codeUnits,
  )).concatenation();
  @override
  Future<void> delete(String name) async => files.remove(name);
}

void main() {
  late CryptoEngine engine;
  late Directory files;

  setUpAll(() async {
    final path = File(_library).absolute.path;
    engine =
        await loadCryptoEngine(path) ??
        (throw StateError('Build it: infra/build-env/build-crypto.sh host'));
  });
  setUp(() async => files = await Directory.systemTemp.createTemp('copy'));
  tearDown(() async => files.delete(recursive: true));

  /// A fresh installation: nothing of what was there before.
  Future<Messaging> install(FakeRelay relay, String name) async {
    final store = MemoryStore();
    final session = RemoteAuthRepository(
      api: ApiClient(relay.client(name), Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: store,
      platform: 'android',
    );
    await session.signInWithGoogle();
    final keys = DeviceKeys(session: session, engine: engine, store: store);
    final mls = await keys.ensurePublished();
    final own = await files.createTemp(name);
    return Messaging(
        session: session,
        mls: mls!,
        store: store,
        blobs: SealedBlobs(MemoryBlobs(), store),
      )
      ..shelf = MediaShelf(
        state: () async => Directory('${own.path}/state'),
        roots: () async => ['${own.path}/phone'],
      );
  }

  final key = Uint8List.fromList(List.filled(32, 9));
  PhoneCopy copyOf(Messaging messaging, _Folder folder) => PhoneCopy(
    folder: folder,
    messaging: messaging,
    store: messaging.store,
    askKey: () async => key,
  );

  test('messages and photos come back after a reinstall', () async {
    final relay = FakeRelay();
    final ann = await install(relay, 'ann');
    final ben = await install(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.sendMedia(
      chat,
      MediaDraft(bytes: _file, mime: 'image/jpeg', width: 8, height: 6),
      caption: 'la plage',
    );
    await ben.sync();
    await ben.fetchFiles();

    final folder = _Folder();
    final first = copyOf(ben, folder);
    // Nothing is written before a folder is chosen.
    await first.save();
    expect(folder.files, isEmpty);
    expect(await first.choose(), 0);
    expect((await first.status()).folder, 'GudVib');
    expect(folder.files, hasLength(2));
    // Nothing of it can be read in the folder.
    for (final sealed in folder.files.values) {
      expect(String.fromCharCodes(sealed), isNot(contains('plage')));
    }

    // Removed, then installed again: the server has nothing left of the file.
    relay.files.clear();
    final again = await install(relay, 'ben');
    expect(await again.conversations(), isEmpty);
    final second = copyOf(again, folder);
    // Choosing again must not replace the copy with the empty history.
    await second.save();
    expect(folder.files, hasLength(2));
    expect(await second.choose(), 1);
    final message = (await again.conversations()).single.messages.single;
    expect(message.text, 'la plage');
    expect(await again.mediaBytes(message.media!), _file);
    expect(folder.files, hasLength(2));

    // What is deleted here leaves the copy.
    await again.edit(chat, (c) => c.messages.clear());
    await second.save();
    expect(folder.files, hasLength(1));
  });

  test('uses its own folder at once, unless an old copy is there', () async {
    final relay = FakeRelay();
    final ann = await install(relay, 'ann');

    // Nothing to choose: written without asking.
    final folder = _Folder()..chosen = 'Documents/GudVib';
    final copy = copyOf(ann, folder);
    expect(await copy.adopt(), isTrue);
    expect((await copy.status()).folder, 'Documents/GudVib');
    expect(folder.files, hasLength(1));

    // An earlier installation left one: the person is asked first.
    final left = _Folder()
      ..chosen = 'Documents/GudVib'
      ..old = true;
    final other = copyOf(await install(relay, 'ben'), left);
    expect(await other.adopt(), isFalse);
    expect(left.files, isEmpty);
    // Left aside, what comes next is still kept.
    expect(await other.adopt(beside: true), isTrue);
    expect(left.files, hasLength(1));
  });
}
