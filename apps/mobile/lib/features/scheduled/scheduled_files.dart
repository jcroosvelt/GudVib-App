// The photos, videos, files and voice notes waiting for their hour, kept in
// the private folder of the application.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'files_memory.dart' if (dart.library.io) 'files_io.dart';

abstract interface class ScheduledFiles {
  Future<void> write(String name, Uint8List bytes);
  Future<Uint8List?> read(String name);
  Future<void> delete(String name);
}

class MemoryScheduledFiles implements ScheduledFiles {
  final _files = <String, Uint8List>{};

  @override
  Future<void> write(String name, Uint8List bytes) async =>
      _files[name] = bytes;

  @override
  Future<Uint8List?> read(String name) async => _files[name];

  @override
  Future<void> delete(String name) async => _files.remove(name);
}

final scheduledFilesProvider = Provider<ScheduledFiles>(
  (ref) => platformScheduledFiles(),
);
