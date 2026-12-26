import 'crypto_engine.dart';

/// No native library on the Web: encryption is not available there.
CryptoEngine? loadCryptoEngine([String? path]) => null;
