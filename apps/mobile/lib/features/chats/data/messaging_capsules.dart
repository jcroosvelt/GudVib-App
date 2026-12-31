part of 'messaging.dart';

/// Time capsules. The words and the key of the file are sealed here; the
/// server keeps them, without their key, until the date.
extension MessagingCapsules on Messaging {
  Future<bool> sendCapsule(
    String chatId,
    DateTime at, {
    String text = '',
    MediaDraft? draft,
  }) async {
    final chat = (await _load())[chatId];
    if (chat != null && !chat.maySend(_userId)) {
      throw ChatFailure(ChatProblem.adminsOnly);
    }
    final media = draft == null ? null : await _upload(draft, [chatId]);
    final clear = utf8.encode(
      jsonEncode({'text': text, 'media': ?media?.toJson()}),
    );
    if (clear.length > maxCapsuleBytes) {
      throw AuthFailure(AuthFailureReason.server, 413);
    }
    final (:sealed, :key) = await sealMedia(Uint8List.fromList(clear));
    final answer = await _post('chats/$chatId/capsules', {
      'sealed': base64.encode(sealed),
      'unlockAt': at.toUtc().toIso8601String(),
      'mediaId': ?media?.id,
    });
    final capsule = Capsule(
      id: answer['id']! as String,
      key: base64.encode(key),
      size: clear.length,
      at: at,
    );
    return _locked(
      () async =>
          _sendOrHold(chatId, Capsule.label, null, null, capsule: capsule),
    );
  }

  /// Asks the server for what is inside. Nothing comes before the date.
  Future<void> openCapsule(String chatId, String messageId) async {
    final capsule = (await _load())[chatId]?.message(messageId)?.capsule;
    if (capsule == null || capsule.opened) return;
    String? text;
    MediaRef? media;
    try {
      final answer = await _get('capsules/${capsule.id}');
      final sealed = answer['sealed'];
      // Still locked: this phone's clock is ahead.
      if (sealed is! String) return;
      final clear = await openMedia(
        base64.decode(sealed),
        base64.decode(capsule.key),
        capsule.size,
      );
      if (clear == null) throw const FormatException('capsule');
      final content = jsonDecode(utf8.decode(clear)) as Map<String, Object?>;
      text = content['text'] as String? ?? '';
      media = MediaRef.fromJson(content['media']);
    } on AuthFailure catch (error) {
      if (error.status != 404) rethrow;
    }
    await edit(chatId, (chat) {
      final message = chat.message(messageId);
      final kept = message?.capsule;
      if (message == null || kept == null) return;
      if (text == null) {
        kept.gone = true;
        return;
      }
      kept
        ..opened = true
        ..text = text;
      if (media != null) {
        message
          ..media = media
          ..toFetch = true;
      }
    });
  }

  /// Its author takes it back before the date.
  Future<void> cancelCapsule(String chatId, String messageId) async {
    final capsule = (await _load())[chatId]?.message(messageId)?.capsule;
    if (capsule == null) return;
    await session.authorised(
      (token) =>
          session.client.deleteJson('capsules/${capsule.id}', token: token),
    );
    await _control(chatId, {'type': 'cancel', 'target': messageId});
  }
}
