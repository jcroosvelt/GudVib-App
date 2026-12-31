import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'scheduled_files.dart';

ScheduledFiles platformScheduledFiles() => _DiskScheduledFiles();

class _DiskScheduledFiles implements ScheduledFiles {
  Future<File> _file(String name) async {
    final root = await getApplicationSupportDirectory();
    final folder = Directory('${root.path}/scheduled');
    await folder.create(recursive: true);
    return File('${folder.path}/$name');
  }

  @override
  Future<void> write(String name, Uint8List bytes) async =>
      (await _file(name)).writeAsBytes(bytes, flush: true);

  @override
  Future<Uint8List?> read(String name) async {
    final file = await _file(name);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> delete(String name) async {
    final file = await _file(name);
    if (await file.exists()) await file.delete();
  }
}
