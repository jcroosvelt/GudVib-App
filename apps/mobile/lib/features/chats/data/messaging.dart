import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/crypto/crypto_engine.dart';
import '../../../core/crypto/mls_client.dart';
import '../../../core/storage/blob_store.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/remote_auth_repository.dart';
import '../../auth/data/session_store.dart';
import 'chat_models.dart';

/// One year: longer values from the other side are ignored.
const _longestTimer = 31536000;

enum ChatProblem {
  /// The other person has no device ready to receive encrypted messages.
  peerNotReady,

  /// This device is not yet in the conversation: the other person adds it by
  /// writing.
  waitingToBeAdded,
}

class ChatFailure implements Exception {
  ChatFailure(this.problem);

  final ChatProblem problem;
}

/// Version 4 UUID, as the server expects for message ids.
String newId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// End-to-end encrypted direct conversations. The server relays ciphertext;
/// the history is only here, in protected storage.
class Messaging {
  Messaging({
    required this.session,
    required this.mls,
    required this.store,
    required this.blobs,
    this.sendsReadReceipts,
  });

  /// Whether this account tells others what it has read. Off when unknown.
  final Future<bool> Function()? sendsReadReceipts;

  /// Messages received and not yet acknowledged to their author.
  final _toAcknowledge = <String, List<String>>{};

  final RemoteAuthRepository session;
  final MlsClient mls;
  final SessionStore store;

  /// Where the sound of voice notes is kept.
  final BlobStore blobs;

  Future<Object?> _queue = Future.value();

  String get _userId => mls.identity.split(':').first;
  String get _historyKey => 'gudvib.chats.${mls.identity}';
  String _voiceKey(String messageId) =>
      'gudvib.voice.${mls.identity}.$messageId';
  String _partKey(String sender, String id, int part) =>
      'gudvib.part.${mls.identity}.$sender.$id.$part';
  String _pendingKey(String chatId) => 'gudvib.commit.${mls.identity}.$chatId';

  /// MLS group identifier of a chat.
  String _group(String chatId) => base64.encode(utf8.encode(chatId));

  /// One operation at a time, across tabs too.
  Future<T> _locked<T>(Future<T> Function() action) {
    final next = _queue.then(
      (_) => exclusive('gudvib.messaging.${mls.identity}', action),
    );
    _queue = next.then<Object?>((_) => null, onError: (_) => null);
    return next;
  }

  /// Expired messages are never handed out; [_purge] erases them.
  Future<Map<String, Conversation>> _load() async {
    final raw = await store.read(_historyKey);
    if (raw == null) return {};
    final chats = {
      for (final item in jsonDecode(raw) as List)
        (item as Map<String, Object?>)['id']! as String: Conversation.fromJson(
          item,
        ),
    };
    for (final chat in chats.values) {
      chat.messages.removeWhere((m) => m.expired);
      if (chat.unread > chat.messages.length) {
        chat.unread = chat.messages.length;
      }
    }
    return chats;
  }

  Future<void> _purge() async {
    final raw = await store.read(_historyKey);
    if (raw == null || !raw.contains('"expiresAt"')) return;
    final chats = await _load();
    await _dropVoices(raw, chats);
    await _save(chats);
  }

  /// Erases the sound of the voice notes that are no longer in [kept].
  Future<void> _dropVoices(
    String before,
    Map<String, Conversation> kept,
  ) async {
    final ids = {
      for (final chat in kept.values)
        for (final message in chat.messages) message.id,
    };
    for (final chat in jsonDecode(before) as List) {
      for (final message
          in (chat as Map<String, Object?>)['messages']! as List) {
        final map = message as Map<String, Object?>;
        if (map['voice'] != null && !ids.contains(map['id'])) {
          await blobs.delete(_voiceKey(map['id']! as String));
        }
      }
    }
  }

  Future<Voice?> voice(ChatMessage message) async {
    final blob = await blobs.get(_voiceKey(message.id));
    if (blob == null) return null;
    // The type, a zero byte, then the sound.
    final end = blob.indexOf(0);
    return Voice(
      blob.sublist(end + 1),
      utf8.decode(blob.sublist(0, end)),
      message.voiceSeconds ?? 0,
    );
  }

  Future<void> _keepVoice(String id, List<int> sound, String mime) => blobs.put(
    _voiceKey(id),
    Uint8List.fromList([...utf8.encode(mime), 0, ...sound]),
  );

  Future<void> _save(Map<String, Conversation> chats) => store.write(
    _historyKey,
    jsonEncode([for (final chat in chats.values) chat.toJson()]),
  );

  /// Pinned conversations first, then the most recent.
  Future<List<Conversation>> conversations() async {
    DateTime last(Conversation c) =>
        c.messages.isEmpty ? DateTime(0) : c.messages.last.sentAt;
    return (await _load()).values.toList()..sort(
      (a, b) => a.pinned != b.pinned
          ? (a.pinned ? -1 : 1)
          : last(b).compareTo(last(a)),
    );
  }

  /// A change that stays on this device (pin, favourite, theme, removal).
  Future<void> edit(String chatId, void Function(Conversation chat) change) =>
      _locked(() async {
        final before = await store.read(_historyKey);
        final chats = await _load();
        final chat = chats[chatId];
        if (chat == null) return;
        change(chat);
        if (before != null) await _dropVoices(before, chats);
        await _save(chats);
      });

  /// Disappearing messages: applies to what is sent from now on, and the other
  /// person follows from the next message received.
  Future<void> setTimer(String chatId, int seconds) => edit(chatId, (chat) {
    chat
      ..timer = seconds
      ..timerAt = DateTime.now().millisecondsSinceEpoch;
  });

  /// Size of the history of each conversation, in bytes.
  Future<Map<String, int>> sizes() async => {
    for (final chat in (await _load()).values)
      chat.id: utf8.encode(jsonEncode(chat.toJson())).length,
  };

  Future<Map<String, Object?>> _get(String path) =>
      session.authorised((token) => session.client.getJson(path, token: token));

  Future<Map<String, Object?>> _post(String path, Map<String, Object?> body) =>
      session.authorised(
        (token) => session.client.postJson(
          path,
          token: token,
          body: body,
          // A part of a voice note takes a while on a slow network.
          timeout: const Duration(seconds: 60),
        ),
      );

  Conversation _conversation(
    Map<String, Conversation> chats,
    Map<String, Object?> chat,
  ) {
    final id = chat['id']! as String;
    final peer = chat['peer']! as Map<String, Object?>;
    final conversation = chats[id] ??= Conversation(
      id: id,
      peerId: peer['userId']! as String,
      username: peer['username']! as String,
      displayName: peer['displayName']! as String,
    );
    conversation
      ..username = peer['username']! as String
      ..displayName = peer['displayName']! as String;
    return conversation;
  }

  /// Starts, or finds again, the conversation with a username.
  Future<String> open(String username) => _locked(() async {
    final chat = await _post('chats/direct', {'username': username});
    final chats = await _load();
    final id = _conversation(chats, chat).id;
    await _save(chats);
    return id;
  });

  Future<void> markRead(String chatId) => _locked(() async {
    final chats = await _load();
    final chat = chats[chatId];
    if (chat == null || chat.unread == 0) return;
    final theirs = [
      for (final message in chat.messages)
        if (!message.mine) message.id,
    ];
    final read = theirs.sublist(max(0, theirs.length - chat.unread));
    chat.unread = 0;
    await _save(chats);
    if (await sendsReadReceipts?.call() ?? false) {
      await _receipt(chatId, 'read', read);
    }
  });

  /// Best effort: a lost receipt only leaves a tick missing, so it never
  /// changes the group and is not retried.
  Future<void> _receipt(String chatId, String status, List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final chat = await _get('chats/$chatId');
      final group = await _members(chatId);
      if (group == null || group['epoch'] != chat['epoch']) return;
      await _transmit(chatId, group['epoch']! as int, newId(), {
        'v': 1,
        'type': 'receipt',
        'status': status,
        'ids': ids,
      });
    } on AuthFailure {
      return;
    } on MlsFailure {
      return;
    }
  }

  /// Encrypts for the group of [epoch] and hands it to the server.
  Future<void> _transmit(
    String chatId,
    int epoch,
    String messageId,
    Map<String, Object?> content,
  ) async {
    final encrypted = await mls.run({
      'op': 'encrypt',
      'groupId': _group(chatId),
      'plaintext': base64.encode(utf8.encode(jsonEncode(content))),
    });
    await _post('chats/$chatId/messages', {
      'clientMessageId': messageId,
      'epoch': epoch,
      'ciphertext': encrypted['message'],
    });
  }

  /// An empty emoji takes the reaction back.
  Future<void> react(String chatId, String messageId, String emoji) => _control(
    chatId,
    {'type': 'reaction', 'target': messageId, 'text': emoji},
  );

  Future<void> correct(String chatId, String messageId, String text) =>
      _control(chatId, {'type': 'edit', 'target': messageId, 'text': text});

  Future<void> deleteForAll(String chatId, String messageId) =>
      _control(chatId, {'type': 'delete', 'target': messageId});

  /// A change to a message: sent like a message, then applied here.
  Future<void> _control(String chatId, Map<String, Object?> change) =>
      _locked(() async {
        final content = {'v': 1, ...change};
        for (var attempt = 0; ; attempt++) {
          try {
            await _receive();
            await _transmit(
              chatId,
              await _alignDevices(chatId),
              newId(),
              content,
            );
            break;
          } on AuthFailure catch (error) {
            if (error.status != 409 || attempt >= 2) rethrow;
          }
        }
        final chats = await _load();
        final chat = chats[chatId];
        if (chat == null) return;
        await _apply(chat, _userId, content);
        await _save(chats);
      });

  /// What someone did to messages. Only an author corrects or deletes, and
  /// who the author is comes from the encrypted group.
  Future<void> _apply(
    Conversation chat,
    String sender,
    Map<String, Object?> content,
  ) async {
    final mine = sender == _userId;
    if (content['type'] == 'receipt') {
      final ids = content['ids'];
      if (mine || ids is! List) return;
      final status = content['status'] == 'read'
          ? ChatMessage.read
          : ChatMessage.delivered;
      for (final id in ids) {
        final message = chat.message(id is String ? id : null);
        if (message != null && message.mine && message.status < status) {
          message.status = status;
        }
      }
      return;
    }
    final target = content['target'];
    final message = chat.message(target is String ? target : null);
    if (message == null || message.deleted) return;
    final text = content['text'];
    switch (content['type']) {
      case 'reaction' when text is String && text.length <= 16:
        final reaction = text.isEmpty ? null : text;
        if (mine) {
          message.myReaction = reaction;
        } else {
          message.theirReaction = reaction;
        }
      case 'edit'
          when message.mine == mine &&
              message.voiceSeconds == null &&
              text is String &&
              text.trim().isNotEmpty:
        message
          ..text = text
          ..edited = true;
      case 'delete' when message.mine == mine:
        if (message.voiceSeconds != null) {
          await blobs.delete(_voiceKey(message.id));
        }
        message
          ..deleted = true
          ..text = ''
          ..voiceSeconds = null
          ..myReaction = null
          ..theirReaction = null
          ..starred = false
          ..pinned = false;
    }
  }

  /// Sixty digits to compare with the other person, or null before the first
  /// message.
  Future<String?> safetyNumber(String chatId) => _locked(() async {
    final group = await _members(chatId);
    return group?['safetyNumber'] as String?;
  });

  Future<Map<String, Object?>?> _members(String chatId) async {
    try {
      return await mls.run({'op': 'members', 'groupId': _group(chatId)});
    } on MlsFailure catch (error) {
      if (error.code == 'unknown_group') return null;
      rethrow;
    }
  }

  Future<void> send(String chatId, String text, {String? replyTo}) =>
      _locked(() async => _send(chatId, text, replyTo, null));

  Future<void> sendVoice(String chatId, Voice voice, {String? replyTo}) =>
      _locked(() async => _send(chatId, voice.label, replyTo, voice));

  Future<void> _send(
    String chatId,
    String text,
    String? replyTo,
    Voice? voice,
  ) async {
    final id = newId();
    final sentAt = DateTime.now();
    final parts = voice == null
        ? 1
        : (voice.bytes.length / voicePartBytes).ceil();
    if (parts > maxVoiceParts) throw AuthFailure(AuthFailureReason.server, 413);
    var timer = 0;
    var timerAt = 0;
    int? epoch;
    for (var part = 0; part < parts; part++) {
      // Someone else may change the group while we write: start over.
      for (var attempt = 0; ; attempt++) {
        try {
          if (epoch == null) {
            await _receive();
            final chat = (await _load())[chatId];
            timer = chat?.timer ?? 0;
            timerAt = chat?.timerAt ?? 0;
            epoch = await _alignDevices(chatId);
          }
          await _transmit(chatId, epoch, parts == 1 ? id : newId(), {
            'v': 1,
            'id': id,
            'text': text,
            'sentAt': sentAt.toUtc().toIso8601String(),
            'replyTo': ?replyTo,
            if (voice != null)
              'voice': {
                'seconds': voice.seconds,
                'mime': voice.mime,
                'data': base64.encode(
                  voice.bytes.sublist(
                    part * voicePartBytes,
                    min((part + 1) * voicePartBytes, voice.bytes.length),
                  ),
                ),
                if (parts > 1) ...{'part': part, 'parts': parts},
              },
            if (timerAt > 0) 'timer': {'seconds': timer, 'at': timerAt},
          });
          break;
        } on AuthFailure catch (error) {
          if (error.status != 409 || attempt >= 2) rethrow;
          epoch = null;
        }
      }
    }
    final chats = await _load();
    chats[chatId]?.messages.add(
      ChatMessage(
        id: id,
        text: text,
        sentAt: sentAt,
        mine: true,
        replyTo: replyTo,
        voiceSeconds: voice?.seconds,
        expiresAt: timer > 0 ? sentAt.add(Duration(seconds: timer)) : null,
      ),
    );
    if (voice != null) await _keepVoice(id, voice.bytes, voice.mime);
    await _save(chats);
  }

  /// The whole sound once every part is here, null while parts are missing.
  /// Parts arrive in order, the last one completes the note.
  Future<List<int>?> _assemble(
    String sender,
    String id,
    Map<String, Object?> voice,
    Uint8List data,
  ) async {
    final part = voice['part'];
    final parts = voice['parts'];
    if (part == null && parts == null) return data;
    if (part is! int ||
        parts is! int ||
        parts < 2 ||
        parts > maxVoiceParts ||
        part < 0 ||
        part >= parts) {
      return null;
    }
    if (part < parts - 1) {
      await blobs.put(_partKey(sender, id, part), data);
      return null;
    }
    final sound = <int>[];
    for (var i = 0; i < parts - 1; i++) {
      final piece = await blobs.get(_partKey(sender, id, i));
      if (piece == null) return null;
      sound.addAll(piece);
    }
    for (var i = 0; i < parts - 1; i++) {
      await blobs.delete(_partKey(sender, id, i));
    }
    return sound..addAll(data);
  }

  /// Returns once the server has something for this device, or after a while.
  /// Holds nothing back: sending goes on meanwhile.
  Future<({bool waiting, List<String> typing})> waitForNews() async {
    final answer = await session.authorised(
      (token) => session.client.getJson(
        'me/envelopes/wait',
        token: token,
        timeout: const Duration(seconds: 40),
      ),
    );
    return (
      waiting: answer['waiting'] == true,
      typing: [...?(answer['typing'] as List?)?.whereType<String>()],
    );
  }

  /// Says that something is being written, without saying what. The server
  /// passes it on only if the settings allow it, and keeps nothing.
  Future<void> sendTyping(String chatId) => session.authorised(
    (token) => session.client.postJson('chats/$chatId/typing', token: token),
  );

  /// Fetches and decrypts what is waiting. True if anything arrived.
  Future<bool> sync() => _locked(() async {
    await _purge();
    return _receive();
  });

  /// Makes the group hold exactly the devices of the chat; returns its epoch.
  Future<int> _alignDevices(String chatId) async {
    await _finishCommit(chatId);
    final chat = await _get('chats/$chatId');
    final serverEpoch = chat['epoch']! as int;
    final devices = {
      for (final device in chat['devices']! as List)
        (device as Map<String, Object?>)['identity']! as String:
            device['deviceId']! as String,
    };
    final peerId = (chat['peer']! as Map<String, Object?>)['userId']! as String;
    if (!devices.keys.any((identity) => identity.startsWith('$peerId:'))) {
      throw ChatFailure(ChatProblem.peerNotReady);
    }

    var group = await _members(chatId);
    if (group != null && serverEpoch == 0) {
      // Created here but never accepted: start again.
      await mls.run({'op': 'forgetGroup', 'groupId': _group(chatId)});
      group = null;
    }
    if (group == null) {
      if (serverEpoch > 0) throw ChatFailure(ChatProblem.waitingToBeAdded);
      group = await mls.run({'op': 'createGroup', 'groupId': _group(chatId)});
    } else if (group['epoch'] != serverEpoch) {
      // A change is still on its way.
      throw AuthFailure(AuthFailureReason.server, 409);
    }

    final members = {
      for (final member in group['members']! as List)
        (member as Map<String, Object?>)['identity']! as String,
    };
    var epoch = serverEpoch;
    final gone = members.difference(devices.keys.toSet());
    if (gone.isNotEmpty) {
      final removal = await mls.run({
        'op': 'remove',
        'groupId': _group(chatId),
        'identities': gone.toList(),
      });
      epoch = await _publish(chatId, {
        'epoch': epoch,
        'commit': removal['commit'],
      });
    }

    final missing = devices.keys.toSet().difference(members);
    if (missing.isEmpty) return epoch;
    final claimed = await _post('chats/$chatId/key-packages', {
      'deviceIds': [for (final identity in missing) devices[identity]],
    });
    final contacts = [
      for (final item in claimed['items']! as List)
        item as Map<String, Object?>,
    ];
    // The server must not slip anyone else in.
    final added = [
      for (final contact in contacts)
        if (missing.contains(contact['identity'])) contact,
    ];
    if (added.isEmpty) {
      if (epoch == 0) throw ChatFailure(ChatProblem.peerNotReady);
      return epoch;
    }
    final change = await mls.run({
      'op': 'add',
      'groupId': _group(chatId),
      'contacts': added,
    });
    return _publish(chatId, {
      'epoch': epoch,
      'commit': change['commit'],
      'welcome': change['welcome'],
      'welcomeDeviceIds': [
        for (final contact in added) devices[contact['identity']],
      ],
    });
  }

  /// Sends a change and applies it once the server has accepted it.
  Future<int> _publish(String chatId, Map<String, Object?> change) async {
    // Kept until answered: a lost reply must not split the group.
    await store.write(_pendingKey(chatId), jsonEncode(change));
    final epoch = await _finishCommit(chatId);
    if (epoch == null) throw AuthFailure(AuthFailureReason.server, 409);
    return epoch;
  }

  Future<int?> _finishCommit(String chatId) async {
    final pending = await store.read(_pendingKey(chatId));
    if (pending == null) return null;
    int? epoch;
    try {
      final answer = await _post(
        'chats/$chatId/commits',
        jsonDecode(pending) as Map<String, Object?>,
      );
      epoch = answer['epoch']! as int;
    } on AuthFailure catch (error) {
      // Offline or a server fault: try again later.
      if (error.status != 409 && error.status != 400 && error.status != 403) {
        rethrow;
      }
    }
    try {
      await mls.run({
        'op': 'commit',
        'groupId': _group(chatId),
        'accepted': epoch != null,
      });
    } on MlsFailure {
      // Already applied, or the group was replaced meanwhile.
    }
    await store.delete(_pendingKey(chatId));
    return epoch;
  }

  Future<bool> _receive() async {
    final response = await _get('me/envelopes');
    final items = response['items']! as List;
    if (items.isEmpty) return false;
    final chats = await _load();
    final done = <String>[];
    for (final item in items) {
      final envelope = item as Map<String, Object?>;
      final chatId = envelope['chatId']! as String;
      try {
        // A change of ours that the server accepted comes before theirs.
        await _finishCommit(chatId);
        if (envelope['kind'] == 'welcome') {
          await _join(chats, chatId, envelope['ciphertext']! as String);
        } else {
          await _process(chats, chatId, envelope);
        }
      } on MlsFailure {
        // Unreadable for this device (sent before it joined, or replayed):
        // it never will be, so it is dropped.
      }
      // Saved before the server is told it may forget.
      await _save(chats);
      done.add(envelope['id']! as String);
    }
    await _post('me/envelopes/ack', {'ids': done});
    final received = {..._toAcknowledge};
    _toAcknowledge.clear();
    for (final entry in received.entries) {
      await _receipt(entry.key, 'delivered', entry.value);
    }
    return true;
  }

  Future<void> _join(
    Map<String, Conversation> chats,
    String chatId,
    String welcome,
  ) async {
    final chat = await _get('chats/$chatId');
    final conversation = _conversation(chats, chat);
    if (await _members(chatId) != null) {
      await mls.run({'op': 'forgetGroup', 'groupId': _group(chatId)});
    }
    final joined = await mls.run({'op': 'join', 'welcome': welcome});
    final allowed = [_userId, conversation.peerId];
    final strangers = (joined['members']! as List).any((member) {
      final identity = (member as Map<String, Object?>)['identity']! as String;
      return !allowed.contains(identity.split(':').first);
    });
    if (joined['groupId'] != _group(chatId) || strangers) {
      await mls.run({'op': 'forgetGroup', 'groupId': joined['groupId']});
    }
  }

  Future<void> _process(
    Map<String, Conversation> chats,
    String chatId,
    Map<String, Object?> envelope,
  ) async {
    final result = await mls.run({
      'op': 'process',
      'groupId': _group(chatId),
      'message': envelope['ciphertext'],
    });
    if (result['kind'] != 'message') {
      if (result['active'] == false) {
        await mls.run({'op': 'forgetGroup', 'groupId': _group(chatId)});
      }
      return;
    }
    // Who wrote it comes from the encrypted group, not from the server.
    final sender = (result['sender']! as String).split(':').first;
    final conversation =
        chats[chatId] ?? _conversation(chats, await _get('chats/$chatId'));
    final Object? content;
    try {
      content = jsonDecode(
        utf8.decode(base64.decode(result['plaintext']! as String)),
      );
    } on FormatException {
      return;
    }
    if (content is! Map<String, Object?>) return;
    if (content['type'] != null) {
      await _apply(conversation, sender, content);
      return;
    }
    final id = content['id'];
    final text = content['text'];
    if (id is! String || text is! String) return;
    if (conversation.messages.any((m) => m.id == id)) return;
    var seconds = 0;
    final timer = content['timer'];
    if (timer is Map<String, Object?>) {
      final value = timer['seconds'];
      final at = timer['at'];
      if (value is int && at is int && value >= 0 && value <= _longestTimer) {
        seconds = value;
        if (at > conversation.timerAt) {
          conversation
            ..timer = value
            ..timerAt = at;
        }
      }
    }
    final sentAt =
        DateTime.tryParse('${content['sentAt']}')?.toLocal() ?? DateTime.now();
    final replyTo = content['replyTo'];
    int? voiceSeconds;
    List<int>? sound;
    String? mime;
    final voice = content['voice'];
    if (voice is Map<String, Object?>) {
      final length = voice['seconds'];
      final data = voice['data'];
      final type = voice['mime'];
      if (length is int &&
          length > 0 &&
          data is String &&
          data.length <= voicePartBytes * 4 ~/ 3 + 4 &&
          type is String &&
          voiceTypes.contains(type)) {
        final Uint8List piece;
        try {
          piece = base64.decode(data);
        } on FormatException {
          return;
        }
        sound = await _assemble(sender, id, voice, piece);
        // Not a message until its last part.
        if (sound == null) return;
        voiceSeconds = length;
        mime = type;
      }
    }
    final message = ChatMessage(
      id: id,
      text: text,
      voiceSeconds: voiceSeconds,
      sentAt: sentAt,
      mine: sender == _userId,
      replyTo: replyTo is String ? replyTo : null,
      expiresAt: seconds > 0 ? sentAt.add(Duration(seconds: seconds)) : null,
    );
    if (message.expired) return;
    if (sound != null) await _keepVoice(id, sound, mime!);
    conversation.messages.add(message);
    if (sender != _userId) {
      conversation.unread++;
      (_toAcknowledge[chatId] ??= []).add(id);
    }
  }
}
