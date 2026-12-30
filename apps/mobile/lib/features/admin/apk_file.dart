// The application file the administrator chooses on the phone.

import 'apk_file_io.dart'
    if (dart.library.js_interop) 'apk_file_web.dart'
    as platform;

class ApkFile {
  const ApkFile({
    required this.version,
    required this.build,
    required this.length,
    required this.open,
  });

  final String version;

  /// Android's version code.
  final int build;
  final int length;
  final Stream<List<int>> Function() open;
}

/// Null when nothing was chosen. Throws [FormatException] when what was chosen
/// is not the application.
Future<ApkFile?> pickApk() => platform.pickApk();
