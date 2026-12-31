part of 'messaging.dart';

/// What leaves later without this phone. The content is sealed here and the
/// server keeps it until its hour; its key goes now to those it is for,
/// encrypted like any message.
extension MessagingScheduled on Messaging {
  String get _dueKey => '$_historyKey.due';

  Future<Map<String, Object?>> _dueKeys() async {
    final raw = await store.read(_dueKey);
    return raw == null ? {} : jsonDecode(raw) as Map<String, Object?>;
  }

  /// Keeps what opens [id]. Only whoever gave it first may change it.
  Future<void> _keepDueKey(
    String id,
    String sender,
    String chatId,
    String key,
    int size,
  ) async {
    final keys = await _dueKeys();
    final before = keys[id] as Map<String, Object?>?;
    if (before != null && before['from'] != sender) return;
    keys[id] = {
      'from': sender,
      'key': key,
      'size': size,
      'chats': {
        ...?(before?['chats'] as List?)?.cast<String>(),
        chatId,
      }.toList(),
    };
    await store.write(_dueKey, jsonEncode(keys));
  }

  Future<bool> holdsScheduled(String id) async {
    final answer = await _get('scheduled');
    return (answer['items']! as List).any((item) => (item as Map)['id'] == id);
  }

  Future<void> cancelScheduled(String id) => session.authorised(
    (token) => session.client.deleteJson('scheduled/$id', token: token),
  );

  Future<void> scheduleMessages(
    String id,
    DateTime at,
    int everyDays, {
    required List<String> chatIds,
    String? zone,
    String text = '',
    List<MediaDraft> media = const [],
    Voice? voice,
  }) async {
    if (chatIds.isEmpty) throw ChatFailure(ChatProblem.notAMember);
    final chat = chatIds.length > 1 ? null : (await _load())[chatIds.first];
    if (chat != null && !chat.maySend(_userId)) {
      throw ChatFailure(ChatProblem.adminsOnly);
    }
    final noCapture = allowsCapture?.call() == false;
    final refs = <MediaRef>[];
    final items = <Map<String, Object?>>[];
    if (voice != null) {
      final file = await _upload(_voiceDraft(voice), chatIds);
      refs.add(file);
      items.add({
        'text': voice.label,
        'voice': {
          'seconds': voice.seconds,
          'mime': voice.mime,
          'file': file.toJson(),
        },
      });
    } else if (media.isEmpty) {
      items.add({'text': text});
    } else {
      final album = media.length > 1 ? newId() : null;
      for (final (index, draft) in media.indexed) {
        final ref = await _upload(
          album == null ? draft : draft.inAlbum(album),
          chatIds,
        );
        refs.add(ref);
        items.add({'text': index == 0 ? text : '', 'media': ref.toJson()});
      }
    }
    await _schedule(id, at, everyDays, zone, 'chat', chatIds, [
      for (final item in items) {...item, if (noCapture) 'noCapture': true},
    ], refs);
  }

  Future<void> scheduleStatus(
    String id,
    DateTime at,
    int everyDays, {
    required List<String> chatIds,
    String? zone,
    String text = '',
    int background = 0,
    int font = 0,
    String effect = 'none',
    String motion = 'none',
    List<MediaDraft> media = const [],
    Voice? voice,
    bool downloadable = false,
    int days = 1,
  }) async {
    if (chatIds.isEmpty) throw ChatFailure(ChatProblem.notAMember);
    final refs = <MediaRef>[];
    Map<String, Object?>? sound;
    if (voice != null) {
      final file = await _upload(_voiceDraft(voice), chatIds);
      refs.add(file);
      sound = {
        'seconds': voice.seconds,
        'mime': voice.mime,
        'file': file.toJson(),
      };
    }
    final items = <Map<String, Object?>>[];
    for (var index = 0; index < max(1, media.length); index++) {
      MediaRef? file;
      if (media.isNotEmpty) {
        file = await _upload(media[index], chatIds);
        refs.add(file);
      }
      final post = StatusPost(
        days: days,
        noCapture: allowsStatusCapture?.call() == false,
        id: id,
        author: _userId,
        at: at,
        text: index == 0 ? text : '',
        background: background,
        font: font,
        effect: effect,
        motion: motion,
        voiceSeconds: voice?.seconds,
        media: file,
        downloadable: file != null && downloadable,
      );
      items.add({...post.toContent(), 'voice': ?sound});
    }
    await _schedule(id, at, everyDays, zone, 'status', chatIds, items, refs);
  }

  Future<void> schedulePosts(
    String id,
    DateTime at,
    int everyDays, {
    required String channelId,
    required List<Map<String, Object?>> posts,
    String? zone,
  }) async {
    await _post('scheduled', {
      'id': id,
      'kind': 'post',
      'at': at.toUtc().toIso8601String(),
      'everyDays': everyDays,
      'zone': ?zone,
      'channelId': channelId,
      'posts': posts,
    });
  }

  MediaDraft _voiceDraft(Voice voice) => MediaDraft(
    bytes: Uint8List.fromList(voice.bytes),
    mime: voice.mime,
    width: 0,
    height: 0,
    seconds: voice.seconds,
  );

  Future<void> _schedule(
    String id,
    DateTime at,
    int everyDays,
    String? zone,
    String kind,
    List<String> chatIds,
    List<Map<String, Object?>> items,
    List<MediaRef> refs,
  ) async {
    final clear = utf8.encode(jsonEncode({'items': items}));
    final (:sealed, :key) = await sealMedia(Uint8List.fromList(clear));
    final told = <String>[];
    for (final chatId in chatIds) {
      try {
        await _deliver(chatId, {
          'v': 1,
          'type': 'scheduled',
          'id': id,
          'key': base64.encode(key),
          'size': clear.length,
        });
        told.add(chatId);
      } on ChatFailure {
        if (chatIds.length == 1) rethrow;
      } on AuthFailure catch (error) {
        // Blocked or gone: the others still get it.
        if (chatIds.length == 1 ||
            (error.status != 403 && error.status != 404)) {
          rethrow;
        }
      }
    }
    if (told.isEmpty) throw ChatFailure(ChatProblem.notAMember);
    // This phone receives it too, at its hour.
    await _locked(() async {
      for (final chatId in told) {
        await _keepDueKey(
          id,
          _userId,
          chatId,
          base64.encode(key),
          clear.length,
        );
      }
    });
    await _post('scheduled', {
      'id': id,
      'kind': kind,
      'at': at.toUtc().toIso8601String(),
      'everyDays': everyDays,
      'zone': ?zone,
      'chatIds': told,
      'sealed': base64.encode(sealed),
      'mediaIds': [for (final ref in refs) ref.id],
    });
  }

  /// The hour of something scheduled has come: it is fetched, opened with the
  /// key received earlier, and taken as if its writer had just sent it.
  Future<void> _due(
    Map<String, Conversation> chats,
    String chatId,
    String notice,
  ) async {
    final parts = utf8.decode(base64.decode(notice)).split('|');
    if (parts.length != 3) return;
    final [id, run, at] = parts;
    final record = (await _dueKeys())[id];
    if (record is! Map<String, Object?> ||
        !(record['chats']! as List).contains(chatId)) {
      return;
    }
    final Map<String, Object?> answer;
    try {
      answer = await _get('scheduled/$id');
    } on AuthFailure catch (error) {
      // Taken back meanwhile.
      if (error.status == 404) return;
      rethrow;
    }
    final clear = await openMedia(
      base64.decode(answer['sealed']! as String),
      base64.decode(record['key']! as String),
      record['size']! as int,
    );
    if (clear == null) return;
    final items = (jsonDecode(utf8.decode(clear)) as Map)['items'];
    if (items is! List) return;
    final sender = record['from']! as String;
    final conversation =
        chats[chatId] ?? _conversation(chats, await _get('chats/$chatId'));
    for (final (index, item) in items.indexed) {
      if (item is! Map<String, Object?>) continue;
      final status = item['type'] == 'status';
      // A status is one for everyone it goes to; its id says which of them.
      final content = {
        ...item,
        'id': '$id-$run-$index',
        'at': at,
        'sentAt': at,
      };
      if (!status) {
        content.remove('type');
        await _incoming(chats, chatId, conversation, sender, content);
        continue;
      }
      if (content['voice'] case {
        'seconds': final Object? seconds,
        'mime': final Object? mime,
        'file': final Object? file,
      }) {
        final ref = MediaRef.fromJson(file);
        final sound = ref == null ? null : await mediaBytes(ref);
        content['voice'] = sound == null
            ? null
            : {'seconds': seconds, 'mime': mime, 'data': base64.encode(sound)};
      }
      await _applyStatus(conversation, sender, content);
      if (sender != _userId) continue;
      final posts = await _allStatuses();
      for (final post in posts) {
        if (post.mine && post.id == content['id'] && post.group == null) {
          post.targets.add(chatId);
        }
      }
      await _saveStatuses(posts);
    }
  }
}
