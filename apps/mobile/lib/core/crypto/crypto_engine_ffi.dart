import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'crypto_engine.dart';

typedef _Call = Pointer<Uint8> Function(Pointer<Uint8>, Size, Pointer<Size>);
typedef _CallDart = Pointer<Uint8> Function(Pointer<Uint8>, int, Pointer<Size>);
typedef _Free = Void Function(Pointer<Uint8>, Size);
typedef _FreeDart = void Function(Pointer<Uint8>, int);

/// The library built from `packages/crypto`, or null if it is not there.
Future<CryptoEngine?> loadCryptoEngine([String? path]) async {
  final DynamicLibrary library;
  try {
    library = DynamicLibrary.open(path ?? 'libgudvib_crypto.so');
  } on ArgumentError {
    return null;
  }
  final call = library.lookupFunction<_Call, _CallDart>('gudvib_crypto_call');
  final free = library.lookupFunction<_Free, _FreeDart>('gudvib_crypto_free');

  return (Uint8List request) {
    final input = malloc<Uint8>(request.length);
    final length = malloc<Size>();
    try {
      input.asTypedList(request.length).setAll(0, request);
      final output = call(input, request.length, length);
      final size = length.value;
      final response = Uint8List.fromList(output.asTypedList(size));
      output.asTypedList(size).fillRange(0, size, 0);
      free(output, size);
      return response;
    } finally {
      // The request holds the private state: do not leave it in memory.
      input.asTypedList(request.length).fillRange(0, request.length, 0);
      malloc
        ..free(input)
        ..free(length);
    }
  };
}

/// Only one copy of the app runs on a phone.
Future<T> exclusive<T>(String name, Future<T> Function() action) => action();
