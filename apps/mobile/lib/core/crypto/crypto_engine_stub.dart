import 'crypto_engine.dart';

/// A platform with neither native libraries nor JavaScript.
Future<CryptoEngine?> loadCryptoEngine([String? path]) async => null;

Future<T> exclusive<T>(String name, Future<T> Function() action) => action();
