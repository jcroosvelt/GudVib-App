// What a phone does and a browser cannot: keep the file and install it.

import 'update_installer_io.dart'
    if (dart.library.js_interop) 'update_installer_web.dart'
    as platform;

enum UpdateStep { downloading, installing }

abstract interface class UpdateInstaller {
  /// Whether Android lets GudVib install its updates. Asked once.
  Future<bool> allowed();

  Future<void> allow();

  /// Fetches the file, checks it, then asks Android to install it. Throws when
  /// the file is not the announced one or cannot be installed.
  Future<void> install({
    required String url,
    required int size,
    required String sha256,
    required void Function(UpdateStep step, double done) progress,
    required void Function() failed,
  });
}

UpdateInstaller platformUpdateInstaller() => platform.installer();
