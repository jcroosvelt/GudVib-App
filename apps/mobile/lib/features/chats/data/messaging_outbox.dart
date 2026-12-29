part of 'messaging.dart';

/// Messages written without a network. They stay in their conversation and
/// leave, in the order written, when the server can be reached again.
extension MessagingOutbox on Messaging {
  /// Sends now, or keeps the message here. True when it is kept.
  Future<bool> _sendOrHold(
    String chatId,
    String text,
    String? replyTo,
    Voice? voice, {
    String? aboutId,
    String? quote,
    MediaRef? media,
    bool toUpload = false,
    LinkPreview? preview,
  }) async {
    final id = newId();
    final writtenAt = DateTime.now();
    var chat = (await _load())[chatId];
    // Behind those already waiting, to arrive in the order written.
    final behind = chat?.messages.any((m) => m.waiting) ?? false;
    if (!behind && !toUpload) {
      try {
        await _send(
          chatId,
          text,
          replyTo,
          voice,
          aboutId: aboutId,
          quote: quote,
          media: media,
          preview: preview,
          messageId: id,
          writtenAt: writtenAt,
        );
        return false;
      } on AuthFailure catch (error) {
        if (!error.unreachable) rethrow;
      }
    }
    final chats = await _load();
    chat = chats[chatId];
    if (chat == null) throw AuthFailure(AuthFailureReason.offline);
    if (!chat.maySend(_userId)) throw ChatFailure(ChatProblem.adminsOnly);
    if (!chat.isGroup) chat.contact = true;
    chat.messages.add(
      ChatMessage(
        id: id,
        text: text,
        sentAt: writtenAt,
        mine: true,
        from: _userId,
        replyTo: replyTo,
        aboutId: aboutId,
        statusQuote: quote,
        voiceSeconds: voice?.seconds,
        media: media,
        preview: preview,
        waiting: true,
        toUpload: toUpload,
      ),
    );
    if (voice != null) await _keepVoice(id, voice.bytes, voice.mime);
    await _save(chats);
    return true;
  }

  /// Sends what waited, oldest first. Stops as soon as the server is out of
  /// reach again.
  Future<void> flush() => _locked(() async {
    for (final chat in (await _load()).values) {
      for (final message in chat.messages.where((m) => m.waiting).toList()) {
        try {
          await _sendHeld(chat.id, message);
        } on AuthFailure catch (error) {
          if (error.unreachable || const [409, 429].contains(error.status)) {
            return;
          }
          await _giveUp(chat.id, message.id);
        } on ChatFailure catch (error) {
          // The other side is not ready: this conversation waits.
          if (error.problem != ChatProblem.adminsOnly &&
              error.problem != ChatProblem.notAMember) {
            break;
          }
          await _giveUp(chat.id, message.id);
        }
      }
    }
  });

  Future<void> _sendHeld(String chatId, ChatMessage message) async {
    var media = message.media;
    if (message.toUpload && media != null) {
      final sealed = await blobs.get(_mediaKey(media.id));
      if (sealed == null) return _giveUp(chatId, message.id);
      final id = await _store(sealed, [chatId]);
      await blobs.put(_mediaKey(id), sealed);
      await blobs.delete(_mediaKey(media.id));
      media = media.withId(id);
      // Noted at once, so that it is not uploaded twice.
      final chats = await _load();
      chats[chatId]?.message(message.id)
        ?..media = media
        ..toUpload = false;
      await _save(chats);
    }
    Voice? sound;
    if (message.voiceSeconds != null) {
      sound = await voice(message);
      if (sound == null) return _giveUp(chatId, message.id);
    }
    await _send(
      chatId,
      message.text,
      message.replyTo,
      sound,
      aboutId: message.aboutId,
      quote: message.statusQuote,
      media: media,
      preview: message.preview,
      messageId: message.id,
      writtenAt: message.sentAt,
    );
  }

  Future<void> _giveUp(String chatId, String messageId) async {
    final chats = await _load();
    chats[chatId]?.message(messageId)
      ?..waiting = false
      ..failed = true;
    await _save(chats);
  }

  /// Correcting or taking back a message that never left stays on this device.
  Future<bool> _changeUnsent(String chatId, Map<String, Object?> change) async {
    final target = change['target'];
    if (target is! String) return false;
    final chats = await _load();
    final chat = chats[chatId];
    final message = chat?.message(target);
    if (message == null || !(message.waiting || message.failed)) return false;
    final text = change['text'];
    if (change['type'] == 'delete') {
      chat!.messages.remove(message);
      if (message.media != null) await _forgetMedia(message.media!.id);
      if (message.voiceSeconds != null) {
        await blobs.delete(_voiceKey(message.id));
      }
    } else if (change['type'] == 'edit' && text is String) {
      message
        ..text = text
        ..preview = null;
    }
    await _save(chats);
    return true;
  }
}
