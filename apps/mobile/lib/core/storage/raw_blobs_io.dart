import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'blob_store.dart';

BlobStore rawBlobs() => _Files();

/// The files received: the only ones that may go to a memory card. The rest,
/// which the conversations cannot do without, stays in the phone.
const _movable = ['gudvib.media.', 'gudvib.post.'];

bool _moves(String key) => _movable.any(key.startsWith);

Future<Directory> _inside() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/blobs');

/// Where the chosen folder is written, so that every part of the application,
/// open or not, looks in the same place.
Future<File> _marker() async =>
    File('${(await getApplicationSupportDirectory()).path}/media-folder');

/// The folder chosen for the files received, null inside the phone.
Future<String?> mediaFolder() async {
  final marker = await _marker();
  if (!await marker.exists()) return null;
  final path = (await marker.readAsString()).trim();
  return path.isEmpty ? null : path;
}

/// The folder offered on a memory card, null without one.
Future<String?> cardFolder() async {
  if (!Platform.isAndroid) return null;
  final all = await getExternalStorageDirectories() ?? const [];
  return all.length < 2 ? null : '${all[1].path}/blobs';
}

/// Keeps the files received in [folder] from now on, null for the phone, and
/// moves those already there.
Future<void> moveMedia(String? folder) async {
  final before = await mediaFolder();
  if (before == folder) return;
  final from = before == null ? await _inside() : Directory(before);
  final to = folder == null ? await _inside() : Directory(folder);
  await to.create(recursive: true);
  // Said first: what arrives meanwhile goes to the new place.
  await (await _marker()).writeAsString(folder ?? '', flush: true);
  if (!await from.exists()) return;
  await for (final file in from.list()) {
    if (file is! File) continue;
    final name = file.uri.pathSegments.last;
    final String key;
    try {
      key = utf8.decode(base64Url.decode(name));
    } on FormatException {
      continue;
    }
    if (!_moves(key)) continue;
    // A copy then a removal: a card is another volume.
    await file.copy('${to.path}/$name');
    await file.delete();
  }
}

class _Files implements BlobStore {
  /// Where [key] may be, the place of a new file first.
  Future<List<File>> _places(String key) async {
    final name = base64Url.encode(utf8.encode(key));
    final inside = File('${(await _inside()).path}/$name');
    final chosen = _moves(key) ? await mediaFolder() : null;
    return [if (chosen != null) File('$chosen/$name'), inside];
  }

  @override
  Future<void> put(String key, Uint8List bytes) async {
    final places = await _places(key);
    for (final file in places) {
      try {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
        return;
      } on FileSystemException {
        // The card was taken out or is full: the phone then.
        if (file == places.last) rethrow;
      }
    }
  }

  @override
  Future<Uint8List?> get(String key) async {
    for (final file in await _places(key)) {
      if (await file.exists()) return file.readAsBytes();
    }
    return null;
  }

  @override
  Future<void> delete(String key) async {
    for (final file in await _places(key)) {
      if (await file.exists()) await file.delete();
    }
  }
}

/// Erases every file kept by [rawBlobs].
Future<void> wipeRawBlobs() async {
  final chosen = await mediaFolder();
  for (final folder in [
    await _inside(),
    if (chosen != null) Directory(chosen),
  ]) {
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}
