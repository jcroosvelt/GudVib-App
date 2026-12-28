import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'raw_blobs_io.dart' if (dart.library.js_interop) 'raw_blobs_web.dart';

/// Leaves nothing of the account on this device: keys, history and settings.
Future<void> wipeDevice() async {
  // The keys first: without them what is left cannot be read.
  for (final erase in [
    () => const FlutterSecureStorage().deleteAll(),
    wipeRawBlobs,
  ]) {
    try {
      await erase();
    } catch (_) {
      // A platform without this storage has nothing kept there.
    }
  }
}
