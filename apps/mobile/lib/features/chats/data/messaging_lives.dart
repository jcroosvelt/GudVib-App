part of 'messaging.dart';

/// Live broadcasts announced to this device, and the announcing of mine.
extension MessagingLives on Messaging {
  String get _liveKey => 'gudvib.lives.${mls.identity}';

  Future<List<LiveInvite>> _allLives() async {
    final raw = await store.read(_liveKey);
    if (raw == null) return [];
    return [
      for (final item in jsonDecode(raw) as List)
        LiveInvite.fromJson(item as Map<String, Object?>),
    ];
  }

  Future<void> _saveLives(List<LiveInvite> lives) => store.write(
    _liveKey,
    jsonEncode([for (final live in lives) live.toJson()]),
  );

  /// Those that may still be on air; the server says which are.
  Future<List<LiveInvite>> lives() async => [
    for (final live in await _allLives())
      if (!live.expired) live,
  ];

  /// Gives the key of my broadcast to these conversations. Returns the accounts
  /// it reached.
  Future<List<String>> shareLive(
    List<String> chatIds, {
    required String id,
    required String key,
    required bool video,
    String title = '',
  }) async {
    final peers = {
      for (final chat in await conversations()) chat.id: chat.peerId,
    };
    final content = {
      'v': 1,
      'type': 'live',
      'id': id,
      'key': key,
      'video': video,
      'at': DateTime.now().toUtc().toIso8601String(),
      if (title.isNotEmpty) 'title': title,
      if (allowsStatusCapture?.call() == false) 'noCapture': true,
    };
    final reached = <String>[];
    AuthFailure? failure;
    for (final chatId in chatIds) {
      final peer = peers[chatId];
      if (peer == null || peer.isEmpty) continue;
      try {
        await _deliver(chatId, content);
        reached.add(peer);
      } on ChatFailure {
        // Not ready to receive: the others still get it.
      } on AuthFailure catch (error) {
        // Blocked or gone: not a failure of the broadcast.
        if (error.status != 403 && error.status != 404) failure = error;
      }
    }
    if (reached.isEmpty && failure != null) throw failure;
    return reached;
  }

  Future<void> _applyLive(
    Conversation chat,
    String sender,
    Map<String, Object?> content,
  ) async {
    // Only one's own direct conversation announces a broadcast.
    if (chat.isGroup || sender == _userId || sender != chat.peerId) return;
    final id = content['id'];
    final key = content['key'];
    final video = content['video'];
    if (id is! String || !_callId.hasMatch(id)) return;
    if (key is! String || !_callKey.hasMatch(key)) return;
    if (video is! bool) return;
    final title = content['title'];
    final live = LiveInvite(
      id: id,
      chatId: chat.id,
      author: sender,
      key: key,
      video: video,
      at: DateTime.tryParse('${content['at']}')?.toLocal() ?? DateTime.now(),
      title: title is String && title.length <= LiveInvite.maxTitle
          ? title
          : '',
      noCapture: content['noCapture'] == true,
    );
    if (live.expired) return;
    // One broadcast per person: the latest replaces the previous.
    await _saveLives([
      for (final other in await lives())
        if (other.author != sender) other,
      live,
    ]);
  }
}
