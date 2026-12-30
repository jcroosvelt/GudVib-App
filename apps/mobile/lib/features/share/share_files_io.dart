import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// Removes the copy of a shared file, and its folder.
Future<void> forgetShared(String path) async {
  try {
    await File(path).parent.delete(recursive: true);
  } on FileSystemException {
    // Already gone.
  }
}

Widget sharedImage(String path, Widget otherwise) => Image.file(
  File(path),
  fit: BoxFit.cover,
  cacheWidth: 276,
  errorBuilder: (_, _, _) => otherwise,
);
