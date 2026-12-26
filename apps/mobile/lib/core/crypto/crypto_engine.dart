import 'dart:typed_data';

export 'crypto_engine_stub.dart'
    if (dart.library.ffi) 'crypto_engine_ffi.dart'
    if (dart.library.js_interop) 'crypto_engine_web.dart';

/// One JSON request in, one JSON response out (see `packages/crypto`).
typedef CryptoEngine = Uint8List Function(Uint8List request);
