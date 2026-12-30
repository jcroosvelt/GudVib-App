part of 'messaging.dart';

/// Photos and videos: encrypted here, stored as ciphertext for a while, their
/// key inside the encrypted message only.
extension MessagingMedia on Messaging {
  String _mediaKey(String id) => 'gudvib.media.${mls.identity}.$id';

  /// Stores the file for [chatIds]. [status] files only live a day.
  Future<MediaRef> _upload(
    MediaDraft draft,
    List<String> chatIds, {
    bool status = false,
  }) async {
    final (:sealed, :key) = await _seal(draft);
    final id = await _store(sealed, chatIds, status: status);
    await blobs.put(_mediaKey(id), sealed);
    return _ref(id, key, draft);
  }

  Future<({Uint8List sealed, List<int> key})> _seal(MediaDraft draft) async {
    if (draft.bytes.length > maxMediaBytes) {
      throw AuthFailure(AuthFailureReason.server, 413);
    }
    final (:sealed, :key) = await sealMedia(draft.bytes);
    return (sealed: sealed, key: key);
  }

  /// Hands the sealed file to the server, which gives it its id.
  Future<String> _store(
    Uint8List sealed,
    List<String> chatIds, {
    bool status = false,
  }) async {
    final digest = await Sha256().hash(sealed);
    final answer = await _post('media', {
      'byteSize': sealed.length,
      'purpose': status ? 'status' : 'message',
    });
    final id = answer['id']! as String;
    await session.authorised((_) async {
      await session.client.putBytes(answer['url']! as String, sealed);
      return const {};
    });
    await _post('media/$id/complete', {
      'chatIds': chatIds,
      'digest': base64.encode(digest.bytes),
    });
    return id;
  }

  MediaRef _ref(String id, List<int> key, MediaDraft draft) {
    return MediaRef(
      id: id,
      key: base64.encode(key),
      mime: draft.mime,
      size: draft.bytes.length,
      width: draft.width,
      height: draft.height,
      seconds: draft.seconds,
      thumb: draft.thumb == null ? null : base64.encode(draft.thumb!),
      name: draft.name,
    );
  }

  /// To read a video while it downloads. Null when this device already holds
  /// the file: it is then read whole.
  Future<MediaSource?> mediaSource(MediaRef ref) async {
    if (await blobs.get(_mediaKey(ref.id)) != null) return null;
    Future<String> ask() async =>
        (await _get('media/${ref.id}'))['url']! as String;
    var link = await ask();
    Future<Uint8List> fetch(int start, int end) async {
      late Uint8List bytes;
      await session.authorised((_) async {
        bytes = await session.client.getRange(link, start, end);
        return const {};
      });
      return bytes;
    }

    return (
      key: base64.decode(ref.key),
      size: ref.size,
      mime: ref.mime,
      fetch: (start, end) async {
        try {
          return await fetch(start, end);
        } on AuthFailure {
          // The link only lasts a few minutes.
          link = await ask();
          return fetch(start, end);
        }
      },
      keep: (sealed) => _keepMedia(ref.id, sealed),
    );
  }

  /// Whether this device already has the file.
  Future<bool> hasFile(MediaRef ref) async =>
      await blobs.get(_mediaKey(ref.id)) != null;

  /// The file in clear, from this device or from the server while it has it.
  /// Null when it is no longer available or does not match its key.
  Future<Uint8List?> mediaBytes(MediaRef ref) async {
    final kept = await blobs.get(_mediaKey(ref.id));
    final key = base64.decode(ref.key);
    if (kept != null) return openMedia(kept, key, ref.size);
    final Uint8List sealed;
    try {
      final link = await _get('media/${ref.id}');
      late Uint8List fetched;
      await session.authorised((_) async {
        fetched = await session.client.getBytes(link['url']! as String);
        return const {};
      });
      sealed = fetched;
    } on AuthFailure catch (error) {
      if (error.status == 404) return null;
      rethrow;
    }
    final clear = await openMedia(sealed, key, ref.size);
    if (clear != null) await _keepMedia(ref.id, sealed);
    return clear;
  }

  /// Keeps the file here and says so: the server erases it once every device
  /// it was sent to has it.
  Future<void> _keepMedia(String id, Uint8List sealed) async {
    await blobs.put(_mediaKey(id), sealed);
    try {
      await _post('media/$id/received', const {});
    } on Exception {
      // Unheard: the server erases it after fourteen days anyway.
    }
  }

  /// Brings in the files received and not yet on this device. True if one came.
  Future<bool> fetchFiles() async {
    if (_fetching) return false;
    _fetching = true;
    var came = false;
    try {
      final waiting = [
        for (final chat in (await _load()).values)
          for (final message in chat.messages)
            if (message.toFetch && message.media != null && !message.expired)
              (
                chat.id,
                chat.isGroup,
                // Not out of the application when the sender protects it.
                !chat.noCapture && message.expiresAt == null,
                message.id,
                message.media!,
              ),
      ];
      for (final (chatId, group, mayLeave, messageId, ref) in waiting) {
        try {
          // Left for later, unless the person already asked for it.
          if (!await hasFile(ref) && !(await mayFetch?.call(ref) ?? true)) {
            continue;
          }
          if (await mediaBytes(ref) != null) {
            came = true;
            if (mayLeave) await onFetched?.call(group, ref);
          }
        } on Exception {
          // Another time.
          continue;
        }
        var still = false;
        await edit(chatId, (chat) {
          final message = chat.message(messageId);
          message?.toFetch = false;
          still = message?.media != null;
        });
        // Cleared or taken back while it was on its way.
        if (!still) await _forgetMedia(ref.id);
      }
    } finally {
      _fetching = false;
    }
    return came;
  }

  /// Sends a photo or a video, with an optional caption.
  Future<bool> sendMedia(
    String chatId,
    MediaDraft draft, {
    String caption = '',
    String? replyTo,
  }) async {
    final chat = (await _load())[chatId];
    if (chat != null && !chat.maySend(_userId)) {
      throw ChatFailure(ChatProblem.adminsOnly);
    }
    // Sealed and kept here first: it still leaves if the application is closed
    // while it uploads.
    final (:sealed, :key) = await _seal(draft);
    final id = newId();
    await blobs.put(_mediaKey(id), sealed);
    final ref = _ref(id, key, draft);
    return _locked(
      () async => _sendOrHold(
        chatId,
        caption.isEmpty ? ref.label : caption,
        replyTo,
        null,
        media: ref,
        toUpload: true,
      ),
    );
  }

  Future<void> _forgetMedia(String id) => blobs.delete(_mediaKey(id));

  /// Frees the space photos and videos of a conversation take on this device.
  /// Favourites stay.
  Future<void> removeMedia(String chatId) => _locked(() async {
    final chats = await _load();
    final chat = chats[chatId];
    if (chat == null) return;
    for (final message in chat.messages) {
      if (message.media == null || message.starred) continue;
      // Freed on purpose: not to be brought back.
      message.toFetch = false;
      await _forgetMedia(message.media!.id);
    }
  });
}
