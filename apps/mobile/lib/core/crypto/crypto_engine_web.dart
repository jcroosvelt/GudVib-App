import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'crypto_engine.dart';

extension type _Module(JSObject _) implements JSObject {
  @JS('default')
  external JSPromise<JSAny?> init();

  @JS('gudvib_crypto_call')
  external JSUint8Array call(JSUint8Array request);
}

/// The WebAssembly built by `infra/build-env/build-crypto.sh web`, or null.
Future<CryptoEngine?> loadCryptoEngine([String? path]) async {
  final url = Uri.parse(web.document.baseURI)
      .resolve(path ?? 'crypto/gudvib_crypto.js')
      .toString();
  try {
    final module = _Module(await importModule(url.toJS).toDart);
    await module.init().toDart;
    return (Uint8List request) => module.call(request.toJS).toDart;
  } on Object {
    return null;
  }
}

/// Holds a lock shared by every tab: two tabs changing the same keys at once
/// would corrupt them.
Future<T> exclusive<T>(String name, Future<T> Function() action) async {
  late T result;
  Object? failure;
  StackTrace? trace;
  Future<void> run() async {
    try {
      result = await action();
    } catch (error, stack) {
      failure = error;
      trace = stack;
    }
  }

  await web.window.navigator.locks
      .request(name, ((web.Lock? lock) => run().toJS).toJS)
      .toDart;
  if (failure != null) Error.throwWithStackTrace(failure!, trace!);
  return result;
}
