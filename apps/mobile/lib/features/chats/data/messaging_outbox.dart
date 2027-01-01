part of 'messaging.dart';

/// Messages written without a network. They stay in their conversation and
/// leave, in the order written, when the server can be reached again.
extension MessagingOutbox on Messaging {
  /// Keeps the message here, then sends it. True if it still has to leave.
  /// Kept first, it is not lost if the application is closed meanwhile.
  Future<bool> _sendOrHold(
    String chatId,
    String text,
    String? replyTo,
    Voice? voice, {
    String? aboutId,
    String? quote,
    MediaRef? media,
    Place? place,
    LivingCard? card,
    Capsule? capsule,
    bool toUpload = false,
    LinkPreview? preview,
    String? messageId,
    bool forwarded = false,
  }) async {
    final id = messageId ?? newId();
    final writtenAt = DateTime.now();
    final chats = await _load();
    final chat = chats[chatId];
    if (chat == null || !chat.maySend(_userId)) {
      // Nothing to keep it in, or not allowed: sending says which.
      var sent = media;
      if (toUpload && media != null) {
        final sealed = await blobs.get(_mediaKey(media.id));
        final stored = await _store(sealed!, [chatId]);
        await blobs.put(_mediaKey(stored), sealed);
        await blobs.delete(_mediaKey(media.id));
        sent = media.withId(stored);
      }
      await _send(
        chatId,
        text,
        replyTo,
        voice,
        aboutId: aboutId,
        quote: quote,
        media: sent,
        place: place,
        card: card,
        capsule: capsule,
        preview: preview,
        messageId: id,
        writtenAt: writtenAt,
        forwarded: forwarded,
      );
      return false;
    }
    // Behind those already waiting, to arrive in the order written.
    final behind = chat.messages.any((m) => m.waiting);
    final message = ChatMessage(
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
      place: place,
      card: card,
      capsule: capsule,
      preview: preview,
      waiting: true,
      toUpload: toUpload,
      forwarded: forwarded,
    );
    chat.messages.add(message);
    if (voice != null) await _keepVoice(id, voice.bytes, voice.mime);
    await _save(chats);
    onHeld?.call();
    if (!behind) {
      try {
        await _sendHeld(chatId, message);
        final kept = (await _load())[chatId]?.message(id);
        return kept?.waiting ?? false;
      } on AuthFailure catch (error) {
        if (!error.unreachable) {
          await _drop(chatId, id);
          rethrow;
        }
      } on ChatFailure catch (error) {
        // Signed out for now: the message waits for their return.
        if (error.problem != ChatProblem.peerNotReady) {
          await _drop(chatId, id);
          rethrow;
        }
        away.add(chatId);
        onHeld?.call();
      } catch (_) {
        await _drop(chatId, id);
        rethrow;
      }
    }
    final held = await _load();
    final kept = held[chatId];
    if (kept != null && !kept.isGroup) {
      kept.contact = true;
      await _save(held);
    }
    return true;
  }

  /// Takes back a message the server refused: the person is told at once.
  Future<void> _drop(String chatId, String messageId) async {
    final chats = await _load();
    final chat = chats[chatId];
    final message = chat?.message(messageId);
    if (message == null) return;
    chat!.messages.remove(message);
    if (message.media != null) await _forgetMedia(message.media!.id);
    if (message.voiceSeconds != null) await _forgetVoice(messageId);
    await _save(chats);
  }

  /// True while a message written here has not left.
  Future<bool> hasWaiting() async =>
      (await _load()).values.any(
        (chat) => chat.messages.any((m) => m.waiting),
      ) ||
      (await _allStatuses()).any((post) => post.mine && post.waiting);

  /// Sends what waited, oldest first. Stops as soon as the server is out of
  /// reach again.
  Future<void> flush() async {
    await _flushMessages();
    await _flushStatuses();
    await _tellRead();
  }

  Future<void> _flushMessages() => _locked(() async {
    for (final chat in (await _load()).values) {
      for (final message in chat.messages.where((m) => m.waiting).toList()) {
        if (mustStop?.call() ?? false) return;
        try {
          await _sendHeld(chat.id, message);
        } on AuthFailure catch (error) {
          if (error.unreachable || const [409, 429].contains(error.status)) {
            return;
          }
          await _giveUp(chat.id, message.id);
        } on ChatFailure catch (error) {
          // The other side is not ready: this conversation waits.
          if (error.problem == ChatProblem.peerNotReady) away.add(chat.id);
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
      // Someone else took over during the upload: it sends it itself.
      if (mustStop?.call() ?? false) return;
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
      place: message.place,
      card: message.card,
      capsule: message.capsule,
      preview: message.preview,
      messageId: message.id,
      writtenAt: message.sentAt,
      forwarded: message.forwarded,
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
      if (message.voiceSeconds != null) await _forgetVoice(message.id);
    } else if (change['type'] == 'pin') {
      message.pinned = change['on'] == true;
    } else if (change['type'] == 'edit' && text is String) {
      message
        ..text = text
        ..preview = null;
    }
    await _save(chats);
    return true;
  }
}
