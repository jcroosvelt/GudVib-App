import 'dart:typed_data';

import 'shelf_names.dart';

/// A browser keeps no folders: everything stays inside the application.
class MediaShelf {
  Future<bool> has(String id) async => false;
  Future<Uint8List?> read(String id, {int? size}) async => null;
  Future<String?> mimeOf(String id) async => null;
  Future<int> length(String id) async => 0;
  Future<bool> put(
    String id,
    Uint8List bytes, {
    required MediaKind kind,
    required String mime,
    String? name,
    bool sent = false,
    bool private = false,
  }) async => false;
  Future<void> remove(String id) async {}
  Future<bool> cardAvailable() async => false;
  Future<bool> onCard() async => false;
  Future<void> moveTo({required bool card}) async {}
  Future<void> wipe() async {}
}
