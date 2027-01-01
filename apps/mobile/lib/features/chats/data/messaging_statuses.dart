part of 'messaging.dart';

/// Statuses one person may keep here, against a flood.
const _statusesPerAuthor = 100;

/// Statuses: sent through the same encrypted conversations as messages, one
/// copy per contact or one in the group, and kept on the devices only.
extension MessagingStatuses on Messaging {
  String get _statusKey => 'gudvib.status.${mls.identity}';
  String _statusVoiceKey(StatusPost post) =>
      'gudvib.status-voice.${mls.identity}.${post.author}.${post.id}';

  Future<List<StatusPost>> _allStatuses() async {
    final raw = await store.read(_statusKey);
    if (raw == null) return [];
    return [
      for (final item in jsonDecode(raw) as List)
        StatusPost.fromJson(item as Map<String, Object?>),
    ];
  }

  Future<void> _saveStatuses(List<StatusPost> posts) => store.write(
    _statusKey,
    jsonEncode([for (final post in posts) post.toJson()]),
  );

  /// Those of the last day, oldest first.
  Future<List<StatusPost>> statuses() async => [
    for (final post in await _allStatuses())
      if (!post.expired) post,
  ]..sort((a, b) => a.at.compareTo(b.at));

  Future<void> _purgeStatuses() async {
    final posts = await _allStatuses();
    final old = posts.where((post) => post.expired).toList();
    if (old.isEmpty) return;
    for (final post in old) {
      await _forgetStatusFiles(post);
    }
    await _saveStatuses([
      for (final post in posts)
        if (!post.expired) post,
    ]);
  }

  Future<void> _forgetStatusFiles(StatusPost post) async {
    await blobs.delete(_statusVoiceKey(post));
    if (post.media != null) await _forgetMedia(post.media!.id);
  }

  /// A file that goes to nobody: kept here, never sent to the server.
  Future<MediaRef> _keepLocally(MediaDraft draft) async {
    final (:sealed, :key) = await sealMedia(draft.bytes);
    final id = newId();
    await blobs.put(_mediaKey(id), sealed);
    return MediaRef(
      id: id,
      key: base64.encode(key),
      mime: draft.mime,
      size: draft.bytes.length,
      width: draft.width,
      height: draft.height,
      seconds: draft.seconds,
      thumb: draft.thumb == null ? null : base64.encode(draft.thumb!),
    );
  }

  Future<Voice?> statusVoice(StatusPost post) async {
    final blob = await blobs.get(_statusVoiceKey(post));
    if (blob == null) return null;
    final end = blob.indexOf(0);
    return Voice(
      blob.sublist(end + 1),
      utf8.decode(blob.sublist(0, end)),
      post.voiceSeconds ?? 0,
    );
  }

  Future<void> _keepStatusVoice(
    StatusPost post,
    List<int> sound,
    String mime,
  ) => blobs.put(
    _statusVoiceKey(post),
    Uint8List.fromList([...utf8.encode(mime), 0, ...sound]),
  );

  /// Encrypts [content] for one conversation, without adding a message there.
  Future<void> _deliver(
    String chatId,
    Map<String, Object?> content, {
    String? shared,
  }) => _locked(() async {
    for (var attempt = 0; ; attempt++) {
      try {
        await _receive();
        final chat = (await _load())[chatId];
        if (content['type'] == 'status' &&
            chat != null &&
            !chat.maySend(_userId)) {
          throw ChatFailure(ChatProblem.adminsOnly);
        }
        await _transmit(
          chatId,
          await _alignDevices(chatId),
          newId(),
          content,
          shared: shared,
        );
        return;
      } on AuthFailure catch (error) {
        if (error.status != 409 || attempt >= 2) rethrow;
      }
    }
  });

  /// Publishes to the conversations [chatIds], or in [group]. Returns how many
  /// of them it reached. Throws when it could reach none for lack of a server.
  Future<({StatusPost post, int reached})> publishStatus({
    String text = '',
    int background = 0,
    int font = 0,
    String effect = 'none',
    String motion = 'none',
    LinkPreview? preview,
    Voice? voice,
    MediaDraft? media,
    bool downloadable = false,
    int days = 1,
    List<String> chatIds = const [],
    String? group,
  }) async {
    if (voice != null &&
        (voice.seconds > maxStatusVoiceSeconds ||
            voice.bytes.length > voicePartBytes)) {
      throw AuthFailure(AuthFailureReason.server, 413);
    }
    if ((media?.seconds ?? 0) > maxStatusVideoSeconds) {
      throw AuthFailure(AuthFailureReason.server, 413);
    }
    final recipients = group == null ? chatIds : [group];
    if (group != null) {
      final chat = (await _load())[group];
      if (chat != null && !chat.maySend(_userId)) {
        throw ChatFailure(ChatProblem.adminsOnly);
      }
    }
    // Sealed and kept here first, as a message is: it waits for the network.
    MediaRef? file;
    if (media != null) {
      if (recipients.isEmpty) {
        file = await _keepLocally(media);
      } else {
        final (:sealed, :key) = await _seal(media);
        final id = newId();
        await blobs.put(_mediaKey(id), sealed);
        file = _ref(id, key, media);
      }
    }
    final post = StatusPost(
      days: days,
      noCapture: allowsStatusCapture?.call() == false,
      preview: preview,
      id: newId(),
      author: _userId,
      at: DateTime.now(),
      group: group,
      text: text,
      background: background,
      font: font,
      effect: effect,
      motion: motion,
      voiceSeconds: voice?.seconds,
      media: file,
      downloadable: file != null && downloadable,
      mine: true,
      seen: true,
      waiting: recipients.isNotEmpty,
      toUpload: file != null && recipients.isNotEmpty,
      pending: [...recipients],
    );
    if (voice != null) await _keepStatusVoice(post, voice.bytes, voice.mime);
    await _locked(() async => _saveStatuses([...await _allStatuses(), post]));
    onHeld?.call();
    try {
      await _sendStatus(post.id);
    } on AuthFailure catch (error) {
      if (!error.unreachable) {
        await _dropStatus(post);
        rethrow;
      }
    } catch (_) {
      await _dropStatus(post);
      rethrow;
    }
    final kept = await _status(post.id) ?? post;
    return (post: kept, reached: kept.targets.length);
  }

  Future<StatusPost?> _status(String id) async =>
      (await _allStatuses()).where((p) => p.mine && p.id == id).firstOrNull;

  /// Changes the status of mine [id], if it is still there.
  Future<void> _noteStatus(String id, void Function(StatusPost) change) =>
      _locked(() async {
        final posts = await _allStatuses();
        for (final post in posts) {
          if (post.mine && post.id == id) change(post);
        }
        await _saveStatuses(posts);
      });

  Future<void> _dropStatus(StatusPost post) async {
    final kept = await _status(post.id) ?? post;
    await _forgetStatusFiles(kept);
    await _locked(
      () async => _saveStatuses([
        for (final p in await _allStatuses())
          if (!(p.mine && p.id == post.id)) p,
      ]),
    );
  }

  /// Whether this status is on its way right now.
  bool uploading(String id) => _leaving.contains(id);

  /// Sends what a waiting status has still to send. Once at a time each.
  Future<void> _sendStatus(String id) async {
    if (!_leaving.add(id)) return;
    try {
      var post = await _status(id);
      if (post == null || !post.waiting) return;
      // Its progress is shown from now.
      onHeld?.call();
      final local = post.media;
      if (post.toUpload && local != null) {
        final sealed = await blobs.get(_mediaKey(local.id));
        if (sealed == null) return await _dropStatus(post);
        final stored = await _store(sealed, post.pending, status: true);
        await blobs.put(_mediaKey(stored), sealed);
        await blobs.delete(_mediaKey(local.id));
        // Noted at once, so that it is not uploaded twice.
        await _noteStatus(id, (p) {
          p
            ..media = local.withId(stored)
            ..toUpload = false;
        });
      }
      // Its day starts now, the same for everyone it goes to.
      await _noteStatus(id, (p) {
        if (p.targets.isEmpty) p.at = DateTime.now();
      });
      post = await _status(id);
      if (post == null) return;
      final voice = post.voiceSeconds == null ? null : await statusVoice(post);
      final content = {
        ...post.toContent(),
        if (voice != null)
          'voice': {
            'seconds': voice.seconds,
            'mime': voice.mime,
            'data': base64.encode(voice.bytes),
          },
      };
      for (final chatId in [...post.pending]) {
        // Taken back meanwhile, or someone else takes over.
        if (await _status(id) == null || (mustStop?.call() ?? false)) return;
        var sent = false;
        try {
          await _deliver(chatId, content);
          sent = true;
        } on ChatFailure {
          if (post.group != null) rethrow;
          // Not ready to receive: the others still get it.
        } on AuthFailure catch (error) {
          // Blocked or gone: not an error of this status.
          if (post.group != null ||
              (error.status != 403 && error.status != 404)) {
            rethrow;
          }
        }
        await _noteStatus(id, (p) {
          p.pending.remove(chatId);
          if (sent) p.targets.add(chatId);
        });
      }
      await _noteStatus(id, (p) => p.waiting = p.pending.isNotEmpty);
    } finally {
      _leaving.remove(id);
    }
  }

  /// Sends the statuses that waited, oldest first.
  Future<void> _flushStatuses() async {
    for (final post in await _allStatuses()) {
      if (!post.mine || !post.waiting) continue;
      if (mustStop?.call() ?? false) return;
      try {
        await _sendStatus(post.id);
      } on AuthFailure catch (error) {
        if (error.unreachable || const [409, 429].contains(error.status)) {
          return;
        }
        await _dropStatus(post);
      } on ChatFailure {
        // Its group no longer takes it.
        await _dropStatus(post);
      }
    }
  }

  /// Takes back one of mine, here and on the devices that got it.
  Future<void> deleteStatus(String id) async {
    final post = (await _allStatuses())
        .where((p) => p.mine && p.id == id)
        .firstOrNull;
    if (post == null) return;
    // A file that never left is only here.
    if (post.media != null && !post.toUpload) {
      try {
        await session.authorised(
          (token) => session.client.deleteJson(
            'media/${post.media!.id}',
            token: token,
          ),
        );
      } on AuthFailure catch (error) {
        // Already gone, or never sent.
        if (error.status != 404) rethrow;
      }
    }
    for (final chatId in post.targets) {
      try {
        await _deliver(chatId, {'v': 1, 'type': 'status-delete', 'id': id});
      } on ChatFailure {
        // It leaves that device within a day anyway.
      } on AuthFailure catch (error) {
        if (error.status != 403 && error.status != 404) rethrow;
      }
    }
    await _forgetStatusFiles(post);
    await _locked(
      () async => _saveStatuses([
        for (final p in await _allStatuses())
          if (!(p.mine && p.id == id)) p,
      ]),
    );
  }

  /// Notes that a status was looked at, or liked, and tells its author if the
  /// settings allow it. A like always tells: it is meant to be seen.
  Future<void> seeStatus(StatusPost post, {bool? liked}) async {
    if (post.mine) return;
    final changed = await _locked(() async {
      final posts = await _allStatuses();
      final kept = posts
          .where((p) => p.author == post.author && p.id == post.id)
          .firstOrNull;
      if (kept == null) return null;
      final first = !kept.seen;
      kept
        ..seen = true
        ..liked = liked ?? kept.liked;
      await _saveStatuses(posts);
      final chatId =
          kept.group ??
          (await _load()).values
              .where((c) => !c.isGroup && c.peerId == kept.author)
              .firstOrNull
              ?.id;
      return (first: first, liked: kept.liked, chatId: chatId);
    });
    final chatId = changed?.chatId;
    if (changed == null || chatId == null) return;
    if (liked == null) {
      if (!changed.first) return;
      if (post.group != null && !(sendsGroupReceipts?.call() ?? true)) return;
      if (!(await sendsReadReceipts?.call() ?? false)) return;
    }
    try {
      await _deliver(chatId, {
        'v': 1,
        'type': 'status-seen',
        'id': post.id,
        'liked': changed.liked,
      });
    } on ChatFailure {
      return;
    } on AuthFailure {
      return;
    }
  }

  /// Tells the author of [post] that it was shared again, and their phone.
  Future<void> tellShared(StatusPost post) async {
    if (post.mine) return;
    final chatId =
        post.group ??
        (await _load()).values
            .where((c) => !c.isGroup && c.peerId == post.author)
            .firstOrNull
            ?.id;
    if (chatId == null) return;
    try {
      await _deliver(chatId, {
        'v': 1,
        'type': 'status-shared',
        'id': post.id,
      }, shared: post.author);
    } on ChatFailure {
      // The status is out: only the notice is missing.
    } on AuthFailure {
      // As above.
    }
  }

  /// A status, a removal or a view from someone else (or another device of
  /// this account).
  Future<void> _applyStatus(
    Conversation chat,
    String sender,
    Map<String, Object?> content,
  ) async {
    final id = content['id'];
    if (id is! String || id.length > 64) return;
    final group = chat.isGroup ? chat.id : null;
    final posts = await _allStatuses();
    final at = posts.indexWhere((p) => p.id == id && p.author == sender);
    switch (content['type']) {
      case 'status-delete':
        if (at < 0) return;
        await _forgetStatusFiles(posts[at]);
        posts.removeAt(at);
      case 'status-seen':
        final mine = posts.where((p) => p.mine && p.id == id).firstOrNull;
        if (mine == null || sender == _userId || mine.group != group) return;
        if (group == null && !mine.targets.contains(chat.id)) return;
        mine.viewers[sender] = content['liked'] == true;
      case 'status-shared':
        // In a group everyone receives it; it concerns the author alone.
        final mine = posts.where((p) => p.mine && p.id == id).firstOrNull;
        if (mine == null || sender == _userId || mine.group != group) return;
        if (group == null && !mine.targets.contains(chat.id)) return;
        mine.sharedBy.add(sender);
      case 'status':
        // Every device holds the rule of the group.
        if (at >= 0 || !chat.maySend(sender)) return;
        final published = DateTime.tryParse('${content['at']}')?.toLocal();
        final text = content['text'];
        if (published == null ||
            published.isAfter(DateTime.now().add(const Duration(minutes: 5))) ||
            text is! String ||
            text.length > maxStatusText ||
            posts.where((p) => p.author == sender).length >=
                _statusesPerAuthor) {
          return;
        }
        int number(String key) {
          final value = content[key];
          return value is int && value >= 0 && value < 100 ? value : 0;
        }

        String name(String key) {
          final value = content[key];
          return value is String && value.length <= 20 ? value : 'none';
        }

        int? seconds;
        List<int>? sound;
        String? mime;
        final voice = content['voice'];
        if (voice is Map<String, Object?>) {
          final length = voice['seconds'];
          final data = voice['data'];
          final type = voice['mime'];
          if (length is! int ||
              length <= 0 ||
              length > maxStatusVoiceSeconds ||
              data is! String ||
              data.length > voicePartBytes * 4 ~/ 3 + 4 ||
              type is! String ||
              !voiceTypes.contains(type)) {
            return;
          }
          try {
            sound = base64.decode(data);
          } on FormatException {
            return;
          }
          seconds = length;
          mime = type;
        }
        final media = MediaRef.fromJson(content['media']);
        if ((media?.seconds ?? 0) > maxStatusVideoSeconds) return;
        final post = StatusPost(
          preview: LinkPreview.fromJson(content['preview']),
          noCapture: content['noCapture'] == true,
          days: statusDays(content['days']),
          id: id,
          author: sender,
          at: published,
          group: group,
          text: text,
          background: number('background'),
          font: number('font'),
          effect: name('effect'),
          motion: name('motion'),
          voiceSeconds: seconds,
          media: media,
          downloadable: content['download'] == true,
          mine: sender == _userId,
          seen: sender == _userId,
        );
        if (post.expired) return;
        if (sound != null) await _keepStatusVoice(post, sound, mime!);
        posts.add(post);
      default:
        return;
    }
    await _saveStatuses(posts);
  }
}
