import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../../core/storage/blob_store.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/remote_auth_repository.dart';

/// How long to wait before a part that did not pass is tried again at once.
const _waits = [Duration(seconds: 2), Duration(seconds: 5)];

/// Sends a sealed file to the server and returns the id it is given.
///
/// A large one goes in parts. With [resume], its id is noted on the device, so
/// that a later try of the same file only sends what did not arrive.
Future<String> sendSealed(
  RemoteAuthRepository session,
  Uint8List sealed, {
  required String purpose,
  required List<String> chatIds,
  ({BlobStore blobs, String owner})? resume,
  List<Duration> waits = _waits,
}) async {
  Future<Map<String, Object?>> post(
    String path, [
    Map<String, Object?>? body,
  ]) => session.authorised(
    (token) =>
        session.client.postJson(path, token: token, body: body ?? const {}),
  );
  Future<void> put(String link, Uint8List bytes) async {
    await session.authorised((_) async {
      await session.client.putBytes(link, bytes);
      return const {};
    });
  }

  final digest = (await Sha256().hash(sealed)).bytes;
  final name = [
    for (final byte in digest) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
  final note = resume == null ? null : 'gudvib.upload.${resume.owner}.$name';

  String? id;
  var partSize = 0;
  var done = const <int>{};
  var complete = false;
  final kept = note == null ? null : await resume!.blobs.get(note);
  if (kept != null) {
    try {
      final begun = utf8.decode(kept);
      final state = await session.authorised(
        (token) => session.client.getJson('media/$begun/parts', token: token),
      );
      id = begun;
      partSize = state['partSize']! as int;
      done = {for (final part in state['done']! as List) part as int};
      complete = state['complete'] == true;
    } on AuthFailure catch (error) {
      // Gone from the server: it starts over.
      if (error.status != 404) rethrow;
    }
  }

  if (id == null) {
    final answer = await post('media', {
      'byteSize': sealed.length,
      'purpose': purpose,
      // Only a file of several parts is worth it.
      if (sealed.length > 5 * 1024 * 1024) 'resumable': true,
    });
    id = answer['id']! as String;
    partSize = answer['partSize'] as int? ?? 0;
    if (partSize == 0) {
      await put(answer['url']! as String, sealed);
    } else if (note != null) {
      await resume!.blobs.put(note, utf8.encode(id));
    }
  }

  if (!complete && partSize > 0) {
    for (var number = 1; (number - 1) * partSize < sealed.length; number++) {
      if (done.contains(number)) continue;
      final start = (number - 1) * partSize;
      final bytes = Uint8List.sublistView(
        sealed,
        start,
        min(start + partSize, sealed.length),
      );
      for (var attempt = 0; ; attempt++) {
        try {
          final link = await post('media/$id/parts/$number');
          await put(link['url']! as String, bytes);
          break;
        } on AuthFailure catch (error) {
          // A cut connection, or a link that ran out on a slow one.
          final passing = error.unreachable || error.status == 403;
          if (!passing || attempt >= waits.length) rethrow;
          await Future<void>.delayed(waits[attempt]);
        }
      }
    }
  }

  await post('media/$id/complete', {
    'chatIds': chatIds,
    'digest': base64.encode(digest),
  });
  if (note != null) await resume!.blobs.delete(note);
  return id;
}
