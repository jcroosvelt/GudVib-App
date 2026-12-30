import 'apk_file.dart';

/// A browser cannot read what an APK holds.
Future<ApkFile?> pickApk() => throw UnsupportedError('apk');
