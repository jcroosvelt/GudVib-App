import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'blob_store.dart';

BlobStore rawBlobs() => _Files();

class _Files implements BlobStore {
  Future<File> _file(String key) async {
    final root = await getApplicationSupportDirectory();
    final folder = Directory('${root.path}/blobs');
    await folder.create(recursive: true);
    return File('${folder.path}/${base64Url.encode(utf8.encode(key))}');
  }

  @override
  Future<void> put(String key, Uint8List bytes) async =>
      (await _file(key)).writeAsBytes(bytes, flush: true);

  @override
  Future<Uint8List?> get(String key) async {
    final file = await _file(key);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> delete(String key) async {
    final file = await _file(key);
    if (await file.exists()) await file.delete();
  }
}

/// Erases every file kept by [rawBlobs].
Future<void> wipeRawBlobs() async {
  final root = await getApplicationSupportDirectory();
  final folder = Directory('${root.path}/blobs');
  if (await folder.exists()) await folder.delete(recursive: true);
}
