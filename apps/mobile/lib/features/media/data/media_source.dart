import 'dart:typed_data';

/// Where a file comes from: [fetch] gives the bytes [start] to [end] - 1 of its
/// ciphertext, [keep] stores it once it has all been read.
typedef MediaSource = ({
  Uint8List key,
  int size,
  String mime,
  Future<Uint8List> Function(int start, int end) fetch,
  Future<void> Function(Uint8List sealed) keep,
});
