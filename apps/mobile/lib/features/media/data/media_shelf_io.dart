import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'shelf_names.dart';

const _channel = MethodChannel('gudvib/device');

Future<void> _ask(String method, [Object? argument]) async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<Object?>(method, argument);
  } on MissingPluginException {
    // While the application is closed; Android then sees to it itself.
  } on PlatformException {
    // Refused: the files are there all the same.
  }
}

/// The folders of the application in the phone's storage, then on a memory
/// card: `Android/media/<application>`, which needs no permission.
Future<List<String>> _phoneRoots() async {
  if (!Platform.isAndroid) return const [];
  // Android creates them when asked for.
  await _ask('mediaDirs');
  final all = await getExternalStorageDirectories() ?? const [];
  return [
    for (final directory in all)
      if (directory.path.contains('/Android/data/'))
        directory.path
            .replaceFirst('/Android/data/', '/Android/media/')
            .replaceFirst(RegExp(r'/files$'), ''),
  ];
}

/// One copy of each file received or sent, in a folder for its kind, where the
/// phone's file manager shows it. What is where is noted inside the
/// application, one small file for each.
class MediaShelf {
  MediaShelf({
    Future<Directory> Function()? state,
    Future<List<String>> Function()? roots,
  }) : _state = state ?? getApplicationSupportDirectory,
       _roots = roots ?? _phoneRoots;

  final Future<Directory> Function() _state;
  final Future<List<String>> Function() _roots;

  Future<File> _note(String id) async => File(
    '${(await _state()).path}/shelf/${base64Url.encode(utf8.encode(id))}',
  );

  Future<File> _cardMark() async => File('${(await _state()).path}/media-card');

  static String _media(String root) => '$root/GudVib/Media';

  /// Where files go, the chosen storage first. Empty where there are none.
  Future<List<String>> _places() async {
    final List<String> roots;
    try {
      roots = await _roots();
    } on MissingPluginException {
      return const [];
    }
    final card = roots.length > 1 && await (await _cardMark()).exists();
    return [for (final root in card ? roots.reversed : roots) _media(root)];
  }

  Future<({String mime, File file})?> _find(String id) async {
    try {
      final note = await _note(id);
      if (!await note.exists()) return null;
      final [mime, path] = (await note.readAsString()).split('\n');
      for (final place in await _places()) {
        final file = File('$place/$path');
        if (await file.exists()) return (mime: mime, file: file);
      }
    } on MissingPluginException {
      return null;
    } on FileSystemException {
      return null;
    }
    return null;
  }

  Future<bool> has(String id) async => await _find(id) != null;

  /// Null when it is not there, or no longer has its [size]: deleted or edited
  /// from the file manager.
  Future<Uint8List?> read(String id, {int? size}) async {
    final found = await _find(id);
    if (found == null) return null;
    final bytes = await found.file.readAsBytes();
    return size == null || bytes.length == size ? bytes : null;
  }

  Future<String?> mimeOf(String id) async => (await _find(id))?.mime;

  Future<int> length(String id) async =>
      await (await _find(id))?.file.length() ?? 0;

  /// Puts a file in the folder of its [kind]. [private] keeps a photo or a
  /// video out of the gallery. False when there is no folder or no room.
  Future<bool> put(
    String id,
    Uint8List bytes, {
    required MediaKind kind,
    required String mime,
    String? name,
    bool sent = false,
    bool private = false,
  }) async {
    final places = await _places();
    if (places.isEmpty) return false;
    final aside = sent
        ? 'Envoyés'
        : private && kind.inGallery
        ? 'Privé'
        : null;
    final folder = [kind.folder, ?aside].join('/');
    try {
      final directory = Directory('${places.first}/$folder');
      await directory.create(recursive: true);
      // The gallery already has what was sent from it.
      if (kind.hidden || aside != null) {
        await File('${directory.path}/.nomedia').create();
      }
      final wanted = shelfName(kind, mime, DateTime.now(), name);
      final dot = wanted.lastIndexOf('.');
      final (stem, extension) = dot > 0
          ? (wanted.substring(0, dot), wanted.substring(dot))
          : (wanted, '');
      var chosen = wanted;
      for (var n = 2; await File('${directory.path}/$chosen').exists(); n++) {
        chosen = '$stem ($n)$extension';
      }
      final file = File('${directory.path}/$chosen');
      await file.writeAsBytes(bytes, flush: true);
      final note = await _note(id);
      await note.parent.create(recursive: true);
      await note.writeAsString('$mime\n$folder/$chosen', flush: true);
      if (!kind.hidden && aside == null) await _ask('scan', file.path);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  Future<void> remove(String id) async {
    final found = await _find(id);
    try {
      if (found != null) {
        await found.file.delete();
        await _ask('scan', found.file.path);
      }
      final note = await _note(id);
      if (await note.exists()) await note.delete();
    } on MissingPluginException {
      // No storage here.
    } on FileSystemException {
      // Already gone.
    }
  }

  Future<bool> cardAvailable() async {
    try {
      return (await _roots()).length > 1;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> onCard() async {
    try {
      return await (await _cardMark()).exists();
    } on MissingPluginException {
      return false;
    }
  }

  /// Moves the GudVib folders to the memory card, or back to the phone.
  Future<void> moveTo({required bool card}) async {
    final roots = await _roots();
    if (roots.length < 2) return;
    final mark = await _cardMark();
    // Said first: what arrives meanwhile goes to the new place.
    if (card) {
      await mark.create(recursive: true);
    } else if (await mark.exists()) {
      await mark.delete();
    }
    final from = Directory(_media(roots[card ? 0 : 1]));
    final to = _media(roots[card ? 1 : 0]);
    if (!await from.exists()) return;
    await for (final entry in from.list(recursive: true)) {
      if (entry is! File) continue;
      final target = File('$to${entry.path.substring(from.path.length)}');
      await target.parent.create(recursive: true);
      // A copy then a removal: a card is another volume.
      await entry.copy(target.path);
      await entry.delete();
    }
  }

  /// Forgets what is where. The files stay: they belong to the person.
  Future<void> wipe() async {
    final notes = Directory('${(await _state()).path}/shelf');
    if (await notes.exists()) await notes.delete(recursive: true);
  }
}
