import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

import 'apk_file.dart';

const _channel = MethodChannel('gudvib/update');

Future<ApkFile?> pickApk() async {
  final picked = await FilePicker.pickFile();
  final path = picked?.path;
  if (path == null) return null;
  final file = File(path);
  final about = await _channel.invokeMapMethod<String, Object?>(
    'inspect',
    file.path,
  );
  if (about case {'version': final String version, 'build': final int build}) {
    return ApkFile(
      version: version,
      build: build,
      length: file.lengthSync(),
      open: file.openRead,
    );
  }
  throw const FormatException('not GudVib');
}
