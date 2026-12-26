import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> recordingPath() async =>
    '${(await getTemporaryDirectory()).path}/voice.m4a';

/// Reads the recording and removes the clear copy from disk.
Future<List<int>> takeRecording(String path) async {
  final file = File(path);
  final bytes = await file.readAsBytes();
  await file.delete();
  return bytes;
}
