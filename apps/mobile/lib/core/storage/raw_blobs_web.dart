import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';

import 'blob_store.dart';

const _name = 'blobs';

BlobStore rawBlobs() => _Indexed();

class _Indexed implements BlobStore {
  Database? _db;

  Future<ObjectStore> _store(String mode) async {
    final db = _db ??= await idbFactoryBrowser.open(
      'gudvib',
      version: 1,
      onUpgradeNeeded: (event) => event.database.createObjectStore(_name),
    );
    return db.transaction(_name, mode).objectStore(_name);
  }

  @override
  Future<void> put(String key, Uint8List bytes) async =>
      (await _store(idbModeReadWrite)).put(bytes, key);

  @override
  Future<Uint8List?> get(String key) async {
    final value = await (await _store(idbModeReadOnly)).getObject(key);
    return value == null ? null : Uint8List.fromList(value as List<int>);
  }

  @override
  Future<void> delete(String key) async =>
      (await _store(idbModeReadWrite)).delete(key);
}

/// Erases everything kept by [rawBlobs].
Future<void> wipeRawBlobs() async {
  final database = await idbFactoryBrowser.open(
    'gudvib',
    version: 1,
    onUpgradeNeeded: (event) => event.database.createObjectStore(_name),
  );
  await database
      .transaction(_name, idbModeReadWrite)
      .objectStore(_name)
      .clear();
}

/// A browser has one place only.
Future<String?> mediaFolder() async => null;

Future<String?> cardFolder() async => null;

Future<void> moveMedia(String? folder) async {}
