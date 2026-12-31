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

  Future<MediaRef> _storeVoice(Voice voice, String chatId) async {
    if (voice.bytes.length > maxMediaBytes) {
      throw AuthFailure(AuthFailureReason.server, 413);
    }
    final (:sealed, :key) = await sealMedia(Uint8List.fromList(voice.bytes));
    return MediaRef(
      id: await _store(sealed, [chatId]),
      key: base64.encode(key),
      mime: voice.mime,
      size: voice.bytes.length,
      width: 0,
      height: 0,
      name: 'vocal.${voice.mime.endsWith('webm') ? 'webm' : 'm4a'}',
    );
  }

  /// Fetches the sound of a voice note received, and keeps it like the others.
  Future<Uint8List?> _bringVoice(String messageId, MediaRef file) async {
    final sound = await mediaBytes(file);
    if (sound == null) return null;
    await _keepVoice(messageId, sound, file.mime);
    await blobs.delete(_mediaKey(file.id));
    return sound;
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
      album: draft.album,
    );
  }

  /// To read a video while it downloads. Null when this device already holds
  /// the file: it is then read whole.
  Future<MediaSource?> mediaSource(MediaRef ref) async {
    if (await hasFile(ref)) return null;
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
      await shelf?.has(ref.id) == true ||
      await blobs.get(_mediaKey(ref.id)) != null;

  /// The file in clear, from this device or from the server while it has it.
  /// Null when it is no longer available or does not match its key.
  Future<Uint8List?> mediaBytes(MediaRef ref) async {
    final filed = await shelf?.read(ref.id, size: ref.size);
    if (filed != null) return filed;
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
            if (message.toFetch && !message.expired)
              if (message.media ?? message.voiceFile case final ref?)
                (chat.id, message.id, ref, message.media == null),
      ];
      for (final (chatId, messageId, ref, spoken) in waiting) {
        var voiceHere = false;
        try {
          // Left for later, unless the person already asked for it.
          // Voice notes are small and always come in.
          if (spoken) {
            voiceHere = await _bringVoice(messageId, ref) != null;
            if (voiceHere) came = true;
          } else {
            if (!await hasFile(ref) && !(await mayFetch?.call(ref) ?? true)) {
              continue;
            }
            if (await mediaBytes(ref) != null) came = true;
          }
        } on Exception {
          // Another time.
          continue;
        }
        var still = false;
        await edit(chatId, (chat) {
          final message = chat.message(messageId);
          message?.toFetch = false;
          if (voiceHere) message?.voiceFile = null;
          still = spoken
              ? message?.voiceSeconds != null
              : message?.media != null;
        });
        // Cleared or taken back while it was on its way.
        if (!still) {
          spoken ? await _forgetVoice(messageId) : await _forgetMedia(ref.id);
        }
      }
      await _locked(_shelve);
    } finally {
      _fetching = false;
    }
    return came;
  }

  /// Moves into the phone's folders what is still kept inside: files received
  /// or sent, and voice notes. What disappears, or what its sender protects
  /// from copies, stays sealed in the application.
  Future<void> _shelve() async {
    final shelf = this.shelf;
    if (shelf == null) return;
    for (final chat in (await _load()).values) {
      if (chat.noCapture) continue;
      for (final message in chat.messages) {
        if (message.expiresAt != null || message.waiting || message.failed) {
          continue;
        }
        try {
          final ref = message.media;
          if (ref != null && !await shelf.has(ref.id)) {
            await _shelveMedia(shelf, ref, chat.isGroup, sent: message.mine);
          }
          if (message.voiceSeconds != null &&
              message.voiceFile == null &&
              !await shelf.has(message.id)) {
            final sound = await voice(message);
            if (sound != null &&
                await shelf.put(
                  message.id,
                  Uint8List.fromList(sound.bytes),
                  kind: MediaKind.voice,
                  mime: sound.mime,
                  sent: message.mine,
                )) {
              await blobs.delete(_voiceKey(message.id));
            }
          }
        } on Exception {
          // Another time.
          continue;
        }
      }
    }
  }

  Future<void> _shelveMedia(
    MediaShelf shelf,
    MediaRef ref,
    bool group, {
    required bool sent,
  }) async {
    final sealed = await blobs.get(_mediaKey(ref.id));
    if (sealed == null) return;
    final clear = await openMedia(sealed, base64.decode(ref.key), ref.size);
    if (clear == null) return;
    final kind = kindOf(ref);
    final filed = await shelf.put(
      ref.id,
      clear,
      kind: kind,
      mime: ref.mime,
      name: ref.name,
      sent: sent,
      private:
          !sent &&
          kind.inGallery &&
          !(await inGallery?.call(group, ref) ?? false),
    );
    // One copy only.
    if (filed) await blobs.delete(_mediaKey(ref.id));
  }

  /// Sends a photo or a video, with an optional caption.
  Future<bool> sendMedia(
    String chatId,
    MediaDraft draft, {
    String caption = '',
    String? replyTo,
    String? messageId,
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
        messageId: messageId,
      ),
    );
  }

  Future<void> _forgetMedia(String id) async {
    await blobs.delete(_mediaKey(id));
    await shelf?.remove(id);
  }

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

  /// The files of the conversations that may stay on the phone: never those of
  /// a message that disappears, nor of a protected conversation.
  Future<List<KeptFile>> keptFiles() async => [
    for (final chat in (await _load()).values)
      if (!chat.noCapture)
        for (final message in chat.messages)
          if (message.expiresAt == null && !message.waiting && !message.failed)
            if (message.media != null ||
                (message.voiceSeconds != null && message.voiceFile == null))
              KeptFile._(chat.isGroup, message),
  ];

  /// What this device has of a file, without asking the server. Null when it
  /// has nothing.
  Future<({String mime, Uint8List bytes})?> localFile(KeptFile file) async {
    final ref = file._message.media;
    if (ref == null) {
      final sound = await voice(file._message);
      return sound == null
          ? null
          : (mime: sound.mime, bytes: Uint8List.fromList(sound.bytes));
    }
    final filed = await shelf?.read(ref.id, size: ref.size);
    if (filed != null) return (mime: ref.mime, bytes: filed);
    final sealed = await blobs.get(_mediaKey(ref.id));
    if (sealed == null) return null;
    final clear = await openMedia(sealed, base64.decode(ref.key), ref.size);
    return clear == null ? null : (mime: ref.mime, bytes: clear);
  }

  /// Puts back a file that the copy on the phone held.
  Future<void> putBack(KeptFile file, String mime, Uint8List bytes) async {
    final shelf = this.shelf;
    if (shelf == null || await shelf.has(file.id)) return;
    final message = file._message;
    final ref = message.media;
    final kind = ref == null ? MediaKind.voice : kindOf(ref);
    await shelf.put(
      file.id,
      bytes,
      kind: kind,
      mime: mime,
      name: ref?.name,
      sent: message.mine,
      private:
          ref != null &&
          !message.mine &&
          kind.inGallery &&
          !(await inGallery?.call(file._group, ref) ?? false),
    );
  }
}

/// One file of the conversations, a voice note included.
class KeptFile {
  KeptFile._(this._group, this._message);

  final bool _group;
  final ChatMessage _message;

  String get id => _message.media?.id ?? _message.id;
}
