import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/crypto/crypto_engine.dart';
import '../../../core/crypto/mls_client.dart';
import '../../../core/storage/blob_store.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/remote_auth_repository.dart';
import '../../auth/data/session_store.dart';
import '../../backup/data/history_merge.dart';
import '../../browser/link_preview.dart';
import '../../calls/data/calls_repository.dart';
import '../../lives/data/live_invite.dart';
import '../../media/data/media_cipher.dart';
import '../../media/data/media_models.dart';
import '../../media/data/media_shelf.dart';
import '../../media/data/media_source.dart';
import '../../media/data/sealed_upload.dart';
import '../../people/data/device_people.dart';
import '../../stories/data/status_models.dart';
import 'capsule.dart';
import 'chat_models.dart';
import 'living_card.dart';

part 'messaging_capsules.dart';
part 'messaging_lives.dart';
part 'messaging_media.dart';
part 'messaging_outbox.dart';
part 'messaging_scheduled.dart';
part 'messaging_statuses.dart';

/// One year: longer values from the other side are ignored.
const _longestTimer = 31536000;

/// Devices added to a group in one change, as the server accepts.
const _batch = 250;

/// Characters of a group picture once encoded: a small square.
const maxGroupPhoto = 120000;
const maxGroupDescription = 500;

enum ChatProblem {
  /// Only the administrators write in this group.
  adminsOnly,

  /// The other person has no device ready to receive encrypted messages.
  peerNotReady,

  /// Taken out of the group, or gone from it.
  notAMember,
}

class ChatFailure implements Exception {
  ChatFailure(this.problem);

  final ChatProblem problem;
}

/// Version 4 UUID, as the server expects for message ids.
final _callId = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');
final _callKey = RegExp(r'^[A-Za-z0-9_-]{43}$');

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
    this.sendsGroupReceipts,
    this.voiceDays,
    this.allowsCapture,
    this.allowsStatusCapture,
    this.defaultTimer,
  });

  /// Seconds my messages last where a conversation has no timer of its own.
  final int Function()? defaultTimer;

  final bool Function()? allowsStatusCapture;

  /// Whether I let the other side capture our conversations.
  final bool Function()? allowsCapture;

  /// Whether groups are told too.
  final bool Function()? sendsGroupReceipts;

  /// Days the sound of a voice note is kept, 0 or null for always.
  final int Function()? voiceDays;

  /// Whether this account tells others what it has read. Off when unknown.
  final Future<bool> Function()? sendsReadReceipts;

  /// True once the sending of what waits must stop: someone else takes over.
  bool Function()? mustStop;

  /// The statuses being sent right now.
  final _leaving = <String>{};

  /// Called as soon as a message is kept here before being sent.
  void Function()? onHeld;

  /// Whether a file received may be downloaded without asking, right now.
  Future<bool> Function(MediaRef ref)? mayFetch;

  /// The GudVib folders of the phone, null where there are none.
  MediaShelf? shelf;

  /// Whether a photo or a video received may show in the phone's gallery.
  Future<bool> Function(bool group, MediaRef ref)? inGallery;

  /// Conversations where nobody can receive for now: what is written there
  /// waits for their return.
  final away = <String>{};

  /// Messages received and not yet acknowledged to their author.
  final _toAcknowledge = <String, List<String>>{};

  /// Groups begun again by someone who may not know their name any more.
  final _retell = <String, int>{};
  var _fetching = false;
  final _ringing = <IncomingCall>[];

  /// Calls announced since the last time this was asked.
  List<IncomingCall> takeRinging() {
    final calls = [..._ringing];
    _ringing.clear();
    return calls;
  }

  final RemoteAuthRepository session;
  final MlsClient mls;
  final SessionStore store;

  /// Where the sound of voice notes is kept.
  final BlobStore blobs;

  Future<Object?> _queue = Future.value();
  Future<Object?> _noted = Future.value();

  String get userId => mls.identity.split(':').first;
  String get _userId => userId;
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
    for (final MapEntry(:key, :value) in (await _names()).entries) {
      chats[key]?.alias = value;
    }
    // Read since the history was last written.
    for (final MapEntry(:key, :value) in (await _marks()).entries) {
      final chat = chats[key];
      if (chat == null || chat.unread == 0) continue;
      final at = chat.messages.indexWhere((m) => m.id == value.upTo);
      if (at < 0) continue;
      final after = chat.messages.skip(at + 1).where((m) => !m.mine).length;
      chat.unread = min(chat.unread, after);
    }
    return chats;
  }

  Future<void> _purge() async {
    final raw = await store.read(_historyKey);
    final days = voiceDays?.call() ?? 0;
    if (raw == null) return;
    if (!raw.contains('"expiresAt"') && !(days > 0 && _hasVoice(raw))) return;
    final chats = await _load();
    await _dropVoices(raw, chats);
    if (days > 0) {
      final limit = DateTime.now().subtract(Duration(days: days));
      for (final chat in chats.values) {
        await _forgetSounds(chat, (m) => m.sentAt.isBefore(limit));
      }
    }
    await _save(chats);
  }

  bool _hasVoice(String raw) => raw.contains('"voice":');

  /// Erases the sound of the voice notes that [chosen] picks, favourites
  /// excepted. The message and its length stay.
  Future<void> _forgetSounds(
    Conversation chat,
    bool Function(ChatMessage message) chosen,
  ) async {
    for (final message in chat.messages) {
      if (message.voiceSeconds == null || message.starred) continue;
      if (!chosen(message)) continue;
      await _forgetVoice(message.id);
      message.voiceSeconds = null;
    }
  }

  /// Frees the space the voice notes of a conversation take on this device.
  Future<void> removeVoices(String chatId) => _locked(() async {
    final chats = await _load();
    final chat = chats[chatId];
    if (chat == null) return;
    await _forgetSounds(chat, (_) => true);
    await _save(chats);
  });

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
        if (ids.contains(map['id'])) continue;
        if (map['voice'] != null) await _forgetVoice(map['id']! as String);
        if (map['media'] case {'id': final String file}) {
          await _forgetMedia(file);
        }
      }
    }
  }

  Future<void> _forgetVoice(String id) async {
    await blobs.delete(_voiceKey(id));
    await shelf?.remove(id);
  }

  Future<Voice?> voice(ChatMessage message) async {
    final filed = await shelf?.read(message.id);
    if (filed != null) {
      return Voice(
        filed,
        await shelf!.mimeOf(message.id) ?? 'audio/mp4',
        message.voiceSeconds ?? 0,
      );
    }
    final blob = await blobs.get(_voiceKey(message.id));
    if (blob == null) {
      // Not brought in yet: now, if the server still has it.
      final file = message.voiceFile;
      if (file == null) return null;
      // Never for a message that is no longer here.
      final chat = (await _load()).values
          .where((c) => c.message(message.id)?.voiceFile != null)
          .firstOrNull;
      if (chat == null) return null;
      final sound = await _bringVoice(message.id, file);
      if (sound == null) return null;
      await edit(chat.id, (c) {
        c.message(message.id)
          ?..voiceFile = null
          ..toFetch = false;
      });
      return Voice(sound, file.mime, message.voiceSeconds ?? 0);
    }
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

  /// What a backup keeps.
  Future<List<Map<String, Object?>>> exportHistory() =>
      _locked(() async => historyForBackup((await _load()).values));

  /// Brings back what a backup has and this device does not.
  Future<int> importHistory(List<Object?> history) => _locked(() async {
    final chats = await _load();
    final added = mergeHistory(chats, history);
    await _save(chats);
    return added;
  });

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

  /// Bytes each conversation takes here: its messages, and its voice notes.
  Future<Map<String, ({int messages, int voices, int media})>> sizes() async {
    final result = <String, ({int messages, int voices, int media})>{};
    for (final chat in (await _load()).values) {
      var voices = 0;
      for (final message in chat.messages) {
        if (message.voiceSeconds == null) continue;
        voices +=
            (await blobs.get(_voiceKey(message.id)))?.length ??
            await shelf?.length(message.id) ??
            0;
      }
      var files = 0;
      for (final message in chat.messages) {
        final ref = message.media;
        if (ref == null) continue;
        files +=
            (await blobs.get(_mediaKey(ref.id)))?.length ??
            await shelf?.length(ref.id) ??
            0;
      }
      result[chat.id] = (
        messages: utf8.encode(jsonEncode(chat.toJson())).length,
        voices: voices,
        media: files,
      );
    }
    return result;
  }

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
    if (chat['kind'] == 'group') {
      final conversation = chats[id] ??= Conversation(id: id, isGroup: true);
      conversation.formerNames.addAll({
        for (final MapEntry(:key, :value) in conversation.members.entries)
          key: value.displayName,
      });
      conversation
        ..members = {
          for (final item in chat['members']! as List)
            (item as Map<String, Object?>)['userId']! as String:
                GroupMember.fromJson(item),
        }
        ..left = false
        ..ownerAnonymous = chat['ownerAnonymous'] == true
        ..invited = [
          for (final item in (chat['invited'] as List?) ?? const [])
            (item as Map<String, Object?>)['username']! as String,
        ]
        ..nameFromMembers();
      final settings = chat['settings'];
      if (settings is Map<String, Object?>) {
        conversation
          ..membersCanSend = settings['membersCanSend'] != false
          ..membersCanAdd = settings['membersCanAdd'] == true;
      }
      return conversation;
    }
    final peer = chat['peer']! as Map<String, Object?>;
    final conversation = chats[id] ??= Conversation(
      id: id,
      peerId: peer['userId']! as String,
    );
    conversation
      ..username = peer['username']! as String
      ..displayName = peer['displayName']! as String;
    return conversation;
  }

  /// Records what the server says of a chat.
  Future<void> _remember(Map<String, Object?> chat) async {
    final chats = await _load();
    _conversation(chats, chat);
    await _save(chats);
  }

  Future<void> _markLeft(String chatId) async {
    final chats = await _load();
    final chat = chats[chatId];
    if (chat == null || !chat.isGroup) return;
    chat.left = true;
    await _save(chats);
  }

  Map<String, Object?> _groupInfo(
    String name,
    int at,
    String photo,
    String description,
  ) => {
    'v': 1,
    'type': 'group',
    'name': name,
    'at': at,
    'photo': photo,
    'description': description,
  };

  /// Who may write and add, decided by the administrators.
  Future<void> setGroupSettings(
    String chatId, {
    required bool membersCanSend,
    required bool membersCanAdd,
  }) => _locked(
    () async => _remember(
      await session.authorised(
        (token) => session.client.putJson(
          'chats/$chatId/settings',
          token: token,
          body: {
            'membersCanSend': membersCanSend,
            'membersCanAdd': membersCanAdd,
            // Only administrators change the group's name and picture.
            'membersCanEdit': false,
          },
        ),
      ),
    ),
  );

  /// Creates a group and gives its members its name, which the server never
  /// sees. Returns its id.
  Future<String> createGroup(
    String name,
    List<String> usernames, {
    String photo = '',
    bool anonymous = false,
  }) async {
    final id = await _locked(() async {
      final chat = await _post('chats/group', {
        'usernames': usernames,
        if (anonymous) 'anonymous': true,
      });
      final chats = await _load();
      final conversation = _conversation(chats, chat)
        ..name = name
        ..photo = photo
        ..nameAt = DateTime.now().millisecondsSinceEpoch
        ..nameFromMembers();
      await _save(chats);
      return conversation.id;
    });
    try {
      // Adds the devices of the members, which also sends the name.
      await _sync(id);
    } on AuthFailure {
      // The group exists: the next message completes it.
    } on ChatFailure {
      // Nobody is ready to receive yet.
    }
    return id;
  }

  /// Brings the encrypted group up to date with the members.
  Future<void> _sync(String chatId) => _locked(() async {
    for (var attempt = 0; ; attempt++) {
      try {
        await _receive();
        await _alignDevices(chatId);
        return;
      } on AuthFailure catch (error) {
        if (error.status != 409 || attempt >= 2) rethrow;
      }
    }
  });

  /// The owner of a group is named to the others, or shown as "Admin".
  Future<void> setAnonymous(String chatId, bool anonymous) async {
    final chat = await session.authorised(
      (token) => session.client.putJson(
        'chats/$chatId/anonymity',
        token: token,
        body: {'anonymous': anonymous},
      ),
    );
    await _locked(() => _remember(chat));
  }

  /// Changes the name, the picture or the description. An empty picture
  /// removes it.
  Future<void> editGroup(
    String chatId, {
    String? name,
    String? photo,
    String? description,
  }) async {
    final chat = await _locked(() async => (await _load())[chatId]);
    if (chat == null || !chat.isGroup) return;
    await _control(
      chatId,
      _groupInfo(
        name ?? chat.name,
        DateTime.now().millisecondsSinceEpoch,
        photo ?? chat.photo,
        description ?? chat.description,
      )..remove('v'),
    );
  }

  Future<void> _membership(
    String chatId,
    Future<Map<String, Object?>> Function() change,
  ) async {
    await _locked(() async => _remember(await change()));
    await _sync(chatId);
  }

  Future<void> addMember(String chatId, String username) => _membership(
    chatId,
    () => _post('chats/$chatId/members', {'username': username}),
  );

  Future<void> removeMember(String chatId, String username) => _membership(
    chatId,
    () => session.authorised(
      (token) => session.client.deleteJson(
        'chats/$chatId/members/$username',
        token: token,
      ),
    ),
  );

  Future<void> setRole(String chatId, String username, String role) => _locked(
    () async => _remember(
      await session.authorised(
        (token) => session.client.putJson(
          'chats/$chatId/members/$username/role',
          token: token,
          body: {'role': role},
        ),
      ),
    ),
  );

  Future<void> leaveGroup(String chatId) => _locked(() async {
    await _post('chats/$chatId/leave', const {});
    await _markLeft(chatId);
  });

  /// Asks the server who is in the group now, and lets their devices in.
  Future<void> refreshGroup(String chatId) async {
    try {
      await _sync(chatId);
    } on ChatFailure {
      // Nobody to let in yet, or this device waits to be let in.
    } on AuthFailure catch (error) {
      if (error.status != 404) rethrow;
      await _locked(() => _markLeft(chatId));
    }
  }

  Future<List<Invitation>> invitations() async {
    final answer = await session.authorised(
      (token) => session.client.getJson('me/invitations', token: token),
    );
    return [
      for (final item
          in (answer['items']! as List).cast<Map<String, Object?>>())
        Invitation(
          id: item['id']! as String,
          from: (item['inviter']! as Map)['displayName'] as String,
          handle: (item['inviter']! as Map)['username'] as String,
        ),
    ];
  }

  /// Joins; a member who is there then lets this device into the encryption.
  Future<void> acceptInvitation(String id) => _locked(
    () async => _remember(await _post('me/invitations/$id/accept', const {})),
  );

  Future<void> declineInvitation(String id) async {
    await _post('me/invitations/$id/decline', const {});
  }

  /// Starts, or finds again, the conversation with a username.
  Future<String> open(String username) => _locked(() async {
    final chat = await _post('chats/direct', {'username': username});
    final chats = await _load();
    final id = _conversation(chats, chat).id;
    await _save(chats);
    return id;
  });

  /// What is read counts at once, network or not: it is noted apart, without
  /// waiting for what is being fetched or sent. [seen] is called as soon as it
  /// is noted; the author is told when the network allows it.
  Future<void> markRead(String chatId, {void Function()? seen}) async {
    var noted = false;
    await _noting((marks) async {
      final chat = (await _load())[chatId];
      if (chat == null || chat.unread == 0) return;
      final theirs = [
        for (final message in chat.messages)
          if (!message.mine) message.id,
      ];
      if (theirs.isEmpty) return;
      final read = theirs.sublist(max(0, theirs.length - chat.unread));
      final tell =
          !(chat.isGroup && !(sendsGroupReceipts?.call() ?? true)) &&
          (await sendsReadReceipts?.call() ?? false);
      final owed = [...?marks[chatId]?.tell, if (tell) ...read];
      marks[chatId] = (
        upTo: theirs.last,
        tell: owed.sublist(max(0, owed.length - 200)),
      );
      noted = true;
    });
    if (!noted) return;
    seen?.call();
    await _tellRead();
  }

  String get _namesKey => 'gudvib.names.${mls.identity}';

  Future<Map<String, String>> _names() async {
    final raw = await store.read(_namesKey);
    return raw == null
        ? {}
        : (jsonDecode(raw) as Map<String, Object?>).cast<String, String>();
  }

  /// The name I give the person of [chatId], empty to show their own again.
  /// Noted apart, like what is read: it shows at once, network or not.
  Future<void> rename(String chatId, String name) {
    final next = _noted.then((_) async {
      final names = await _names();
      names[chatId] = name.trim();
      await store.write(_namesKey, jsonEncode(names));
    });
    _noted = next.then<Object?>((_) => null, onError: (_) => null);
    return next;
  }

  String get _readKey => 'gudvib.read.${mls.identity}';

  Future<Map<String, ({String upTo, List<String> tell})>> _marks() async {
    final raw = await store.read(_readKey);
    if (raw == null) return {};
    return {
      for (final MapEntry(:key, :value)
          in (jsonDecode(raw) as Map<String, Object?>).entries)
        key: (
          upTo: (value! as Map<String, Object?>)['upTo']! as String,
          tell: ((value as Map<String, Object?>)['tell']! as List)
              .cast<String>()
              .toList(),
        ),
    };
  }

  /// One change of the marks at a time, never behind the network.
  Future<void> _noting(
    Future<void> Function(Map<String, ({String upTo, List<String> tell})>)
    change,
  ) {
    final next = _noted.then((_) async {
      final marks = await _marks();
      await change(marks);
      await store.write(
        _readKey,
        jsonEncode({
          for (final MapEntry(:key, :value) in marks.entries)
            key: {'upTo': value.upTo, 'tell': value.tell},
        }),
      );
    });
    _noted = next.then<Object?>((_) => null, onError: (_) => null);
    return next;
  }

  /// Tells the authors what was read, including what could not be told before.
  Future<void> _tellRead() => _locked(() async {
    final owed = [
      for (final MapEntry(:key, :value) in (await _marks()).entries)
        if (value.tell.isNotEmpty) (chat: key, ids: value.tell),
    ];
    await _save(await _load());
    for (final (:chat, :ids) in owed) {
      if (!await _receipt(chat, 'read', ids)) continue;
      await _noting((marks) async {
        final mark = marks[chat];
        if (mark == null) return;
        marks[chat] = (
          upTo: mark.upTo,
          tell: mark.tell.where((id) => !ids.contains(id)).toList(),
        );
      });
    }
  });

  /// Best effort: a lost receipt only leaves a tick missing, so it never
  /// changes the group. False when it is worth trying again.
  Future<bool> _receipt(String chatId, String status, List<String> ids) async {
    if (ids.isEmpty) return true;
    try {
      final chat = await _get('chats/$chatId');
      final group = await _members(chatId);
      if (group == null || group['epoch'] != chat['epoch']) return false;
      await _transmit(chatId, group['epoch']! as int, newId(), {
        'v': 1,
        'type': 'receipt',
        'status': status,
        'ids': ids,
      });
      return true;
    } on AuthFailure catch (error) {
      return !error.unreachable;
    } on MlsFailure {
      return true;
    }
  }

  /// Encrypts for the group of [epoch] and hands it to the server.
  Future<void> _transmit(
    String chatId,
    int epoch,
    String messageId,
    Map<String, Object?> content, {
    bool notify = false,
    String? shared,
    String? reactedTo,
  }) async {
    final encrypted = await mls.run({
      'op': 'encrypt',
      'groupId': _group(chatId),
      'plaintext': base64.encode(utf8.encode(jsonEncode(content))),
    });
    await _post('chats/$chatId/messages', {
      'clientMessageId': messageId,
      'epoch': epoch,
      'ciphertext': encrypted['message'],
      // Something to read: the server may tell phones whose app is closed.
      if (notify) 'notify': true,
      // Those written as "@pseudo" in a group are told even if they muted it.
      if (notify) 'mentions': ?await _mentioned(chatId, content['text']),
      // Whose status was shared again: their phone alone is told.
      'shared': ?shared,
      // A new status, for those who want to hear of them.
      if (content['type'] == 'status') 'story': true,
      if (content['type'] == 'pin' && content['on'] == true) 'pinned': true,
      // Whose message was reacted to: their phone alone is told.
      'reactedTo': ?reactedTo,
    });
  }

  Future<List<String>?> _mentioned(String chatId, Object? text) async {
    if (text is! String || !text.contains('@')) return null;
    final chat = (await _load())[chatId];
    if (chat == null || !chat.isGroup) return null;
    final named = mentionedMembers(text, chat.members);
    return named.isEmpty ? null : named;
  }

  /// An empty emoji takes the reaction back.
  Future<void> react(String chatId, String messageId, String emoji) => _control(
    chatId,
    {'type': 'reaction', 'target': messageId, 'text': emoji},
  );

  /// A poll or a list of tasks, sent like any message.
  Future<bool> sendCard(
    String chatId,
    LivingCard card, {
    String? replyTo,
    bool forwarded = false,
  }) => _locked(
    () async => _sendOrHold(
      chatId,
      card.label,
      replyTo,
      null,
      card: card,
      forwarded: forwarded,
    ),
  );

  /// My answers to a poll; none takes them back.
  Future<void> vote(String chatId, String messageId, List<int> choices) =>
      _control(chatId, {
        'type': 'vote',
        'target': messageId,
        'choices': choices,
      });

  Future<void> tick(String chatId, String messageId, int item, bool done) =>
      _control(chatId, {
        'type': 'task',
        'target': messageId,
        'item': item,
        'done': done,
      });

  Future<void> closeCard(String chatId, String messageId) =>
      _control(chatId, {'type': 'close', 'target': messageId});

  Future<void> correct(String chatId, String messageId, String text) =>
      _control(chatId, {'type': 'edit', 'target': messageId, 'text': text});

  Future<void> deleteForAll(String chatId, String messageId) =>
      _control(chatId, {'type': 'delete', 'target': messageId});

  /// A change to a message: sent like a message, then applied here.
  /// Pins a message, or takes the pin away, for everyone in the conversation.
  Future<void> pin(String chatId, String messageId, bool on) =>
      _control(chatId, {'type': 'pin', 'target': messageId, 'on': on});

  /// Who wrote what [change] reacts to, when it is someone else.
  Future<String?> _reacted(String chatId, Map<String, Object?> change) async {
    if (change['type'] != 'reaction' || change['text'] == '') return null;
    final target = change['target'];
    final message = (await _load())[chatId]?.message(
      target is String ? target : null,
    );
    return message == null || message.mine ? null : message.from;
  }

  Future<void> _control(String chatId, Map<String, Object?> change) =>
      _locked(() async {
        final content = {'v': 1, ...change};
        if (await _changeUnsent(chatId, change)) return;
        final about = await _reacted(chatId, change);
        for (var attempt = 0; ; attempt++) {
          try {
            await _receive();
            await _transmit(
              chatId,
              await _alignDevices(chatId),
              newId(),
              content,
              reactedTo: about,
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

  bool _wrote(ChatMessage message, String sender) =>
      message.mine ? sender == _userId : message.from == sender;

  /// What someone did to messages. Only an author corrects or deletes, and
  /// who the author is comes from the encrypted group.
  Future<void> _apply(
    Conversation chat,
    String sender,
    Map<String, Object?> content,
  ) async {
    final mine = sender == _userId;
    if (content['type'] == 'group') {
      final name = content['name'];
      final at = content['at'];
      final photo = content['photo'];
      if (!chat.isGroup || name is! String || at is! int || name.length > 60) {
        return;
      }
      // The first name is taken from whoever brought this device in; later
      // ones only from someone allowed to change it.
      if (chat.name.isNotEmpty &&
          (at <= chat.nameAt || !chat.mayEdit(sender))) {
        return;
      }
      if (photo is String && photo.length <= maxGroupPhoto) chat.photo = photo;
      final description = content['description'];
      if (description is String && description.length <= maxGroupDescription) {
        chat.description = description;
      }
      chat
        ..name = name
        ..nameAt = at
        ..nameFromMembers();
      return;
    }
    if (content['type'] == 'receipt') {
      final ids = content['ids'];
      if (mine || ids is! List) return;
      final status = content['status'] == 'read'
          ? ChatMessage.read
          : ChatMessage.delivered;
      for (final id in ids) {
        final message = chat.message(id is String ? id : null);
        if (message == null || !message.mine) continue;
        var reached = status;
        if (chat.isGroup) {
          // A tick of a group stands for everyone in it.
          (status == ChatMessage.read ? message.readBy : message.deliveredTo)
              .add(sender);
          final others = chat.members.keys.where((id) => id != _userId);
          reached = others.every(message.readBy.contains)
              ? ChatMessage.read
              : others.every(
                  (id) =>
                      message.deliveredTo.contains(id) ||
                      message.readBy.contains(id),
                )
              ? ChatMessage.delivered
              : ChatMessage.sent;
        }
        if (message.status < reached) message.status = reached;
      }
      return;
    }
    final target = content['target'];
    final message = chat.message(target is String ? target : null);
    if (message == null || message.deleted) return;
    final text = content['text'];
    // Only a reaction or taking one's own message back stays open to members
    // of a group where administrators alone write.
    if (content['type'] == 'edit' && !chat.maySend(sender)) return;
    switch (content['type']) {
      // Where administrators alone write, they alone pin.
      case 'pin' when content['on'] is bool && chat.maySend(sender):
        message.pinned = content['on'] == true;
      case 'reaction' when text is String && text.length <= 16:
        final reaction = text.isEmpty ? null : text;
        if (mine) {
          message.myReaction = reaction;
        } else if (reaction == null) {
          message.otherReactions.remove(sender);
        } else {
          message.otherReactions[sender] = reaction;
        }
      case 'cancel' when _wrote(message, sender):
        message.capsule?.gone = true;
      // Members answer even where administrators alone write.
      case 'vote' || 'task' || 'close':
        message.card?.apply(
          mine ? myself : sender,
          content,
          mayClose:
              _wrote(message, sender) || (chat.members[sender]?.admin ?? false),
        );
      case 'edit'
          when _wrote(message, sender) &&
              message.voiceSeconds == null &&
              text is String &&
              text.trim().isNotEmpty:
        message
          ..text = text
          ..preview = null
          ..edited = true;
      case 'delete' when _wrote(message, sender):
        if (message.voiceSeconds != null) await _forgetVoice(message.id);
        if (message.media != null) await _forgetMedia(message.media!.id);
        message
          ..deleted = true
          ..media = null
          ..place = null
          ..card = null
          ..capsule = null
          ..preview = null
          ..text = ''
          ..voiceSeconds = null
          ..voiceFile = null
          ..myReaction = null
          ..otherReactions.clear()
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

  /// True when the message has to wait for the network.
  Future<bool> send(
    String chatId,
    String text, {
    String? replyTo,
    StatusPost? about,
    LinkPreview? preview,
    String? messageId,
    bool forwarded = false,
  }) => _locked(
    () async => _sendOrHold(
      chatId,
      text,
      replyTo,
      null,
      forwarded: forwarded,
      aboutId: about?.id,
      quote: about?.excerpt,
      preview: preview,
      messageId: messageId,
    ),
  );

  Future<bool> sendVoice(
    String chatId,
    Voice voice, {
    String? replyTo,
    String? messageId,
    bool forwarded = false,
  }) => _locked(
    () async => _sendOrHold(
      chatId,
      voice.label,
      replyTo,
      voice,
      messageId: messageId,
      forwarded: forwarded,
    ),
  );

  Future<bool> sendPlace(
    String chatId,
    Place place, {
    String? replyTo,
    bool forwarded = false,
  }) => _locked(
    () async => _sendOrHold(
      chatId,
      placeLabel,
      replyTo,
      null,
      place: place,
      forwarded: forwarded,
    ),
  );

  /// Rings the other person: the key of the call travels like a message.
  Future<void> sendCall(
    String chatId,
    String callId,
    String key, {
    required bool video,
  }) => _locked(
    () async => _send(
      chatId,
      video ? '🎥 Video' : '📞 Audio',
      null,
      null,
      call: {'id': callId, 'key': key, 'media': video ? 'video' : 'audio'},
    ),
  );

  Future<void> _send(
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
    Map<String, String>? call,
    LinkPreview? preview,
    String? messageId,
    DateTime? writtenAt,
    bool forwarded = false,
  }) async {
    final id = messageId ?? newId();
    final sentAt = writtenAt ?? DateTime.now();
    // The sound goes to the file store like any other file.
    MediaRef? sound;
    var timer = 0;
    var timerAt = 0;
    int? epoch;
    // Someone else may change the group while we write: start over.
    for (var attempt = 0; ; attempt++) {
      try {
        if (epoch == null) {
          await _receive();
          final chat = (await _load())[chatId];
          if (chat != null && !chat.maySend(_userId)) {
            throw ChatFailure(ChatProblem.adminsOnly);
          }
          timer = chat?.timer ?? 0;
          timerAt = chat?.timerAt ?? 0;
          final usual = defaultTimer?.call() ?? 0;
          // Only where nobody ever chose, and never for a group's rule.
          if (timerAt == 0 && usual > 0 && chat != null && !chat.isGroup) {
            timer = usual;
            timerAt = DateTime.now().millisecondsSinceEpoch;
          }
          epoch = await _alignDevices(chatId);
        }
        if (voice != null) sound ??= await _storeVoice(voice, chatId);
        await _transmit(chatId, epoch, id, {
          'v': 1,
          if (call != null) ...{'type': 'call', 'call': call},
          'id': id,
          // A version that does not know positions shows the link.
          'text': place == null ? text : '📍 ${place.map}',
          'place': ?place?.toJson(),
          // A version that does not know cards shows the title.
          'card': ?card?.definition(),
          'capsule': ?capsule?.definition(),
          'sentAt': sentAt.toUtc().toIso8601String(),
          'replyTo': ?replyTo,
          'status': ?aboutId,
          'media': ?media?.toJson(),
          'preview': ?preview?.toJson(),
          if (forwarded) 'forwarded': true,
          if (allowsCapture?.call() == false) 'noCapture': true,
          if (voice != null)
            'voice': {
              'seconds': voice.seconds,
              'mime': voice.mime,
              'file': sound!.toJson(),
            },
          if (timerAt > 0) 'timer': {'seconds': timer, 'at': timerAt},
        }, notify: call == null);
        break;
      } on AuthFailure catch (error) {
        if (error.status == 404) {
          await _markLeft(chatId);
          throw ChatFailure(ChatProblem.notAMember);
        }
        if (error.status != 409 || attempt >= 2) rethrow;
        epoch = null;
      }
    }
    final chats = await _load();
    final target = chats[chatId];
    if (target != null && !target.isGroup) target.contact = true;
    if (target != null && timerAt > target.timerAt) {
      target
        ..timer = timer
        ..timerAt = timerAt;
    }
    if (target != null) {
      final message = ChatMessage(
        id: id,
        text: text,
        sentAt: sentAt,
        mine: true,
        from: _userId,
        replyTo: replyTo,
        statusQuote: quote,
        voiceSeconds: voice?.seconds,
        media: media,
        place: place,
        card: card,
        capsule: capsule,
        call: call?['media'],
        preview: preview,
        forwarded: forwarded,
        // A message that waited starts its time when it leaves.
        expiresAt: timer > 0
            ? DateTime.now().add(Duration(seconds: timer))
            : null,
      );
      // One that waited takes its own place again.
      final held = target.messages.indexWhere((m) => m.id == id);
      if (held < 0) {
        target.messages.add(message);
      } else {
        final before = target.messages[held];
        target.messages[held] = message
          ..starred = before.starred
          ..pinned = before.pinned;
      }
    }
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
  Future<({bool waiting, List<String> typing, List<String> changed})>
  waitForNews() async {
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
      changed: [...?(answer['changed'] as List?)?.whereType<String>()],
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
    await _purgeStatuses();
    return _receive();
  });

  /// Makes the group hold exactly the devices of the chat; returns its epoch.
  ///
  /// A device without a usable group (newly installed, or its state lost) does
  /// not wait for the others to write: it begins a new group and lets everyone
  /// in, so that writing is always possible.
  Future<int> _alignDevices(String chatId, {bool caughtUp = false}) async {
    await _finishCommit(chatId);
    final chat = await _get('chats/$chatId');
    final serverEpoch = chat['epoch']! as int;
    final devices = {
      for (final device in chat['devices']! as List)
        (device as Map<String, Object?>)['identity']! as String:
            device['deviceId']! as String,
    };
    await _remember(chat);
    final peerId = (chat['peer'] as Map<String, Object?>?)?['userId'];
    // Someone other than this account must be able to receive.
    if (!devices.keys.any(
      (identity) => peerId == null
          ? !identity.startsWith('$_userId:')
          : identity.startsWith('$peerId:'),
    )) {
      throw ChatFailure(ChatProblem.peerNotReady);
    }
    away.remove(chatId);

    var group = await _members(chatId);
    var restart = false;
    if (serverEpoch > 0 && group?['epoch'] != serverEpoch) {
      if (!caughtUp) {
        // The way in, or the missing change, may be waiting to be fetched.
        for (var i = 0; i < 20 && await _receive(); i++) {}
        return _alignDevices(chatId, caughtUp: true);
      }
      restart = true;
    }
    if (group != null && (serverEpoch == 0 || restart)) {
      await mls.run({'op': 'forgetGroup', 'groupId': _group(chatId)});
      group = null;
    }
    group ??= await mls.run({'op': 'createGroup', 'groupId': _group(chatId)});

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

    final missing = devices.keys.toSet().difference(members).toList();
    if (missing.isEmpty) return epoch;
    // A large group grows by batches: one change could not carry them all.
    var joined = epoch;
    var anyone = false;
    for (var i = 0; i < missing.length; i += _batch) {
      final batch = missing.skip(i).take(_batch).toSet();
      final claimed = await _post('chats/$chatId/key-packages', {
        'deviceIds': [for (final identity in batch) devices[identity]],
      });
      // The server must not slip anyone else in.
      final added = [
        for (final item in claimed['items']! as List)
          if (batch.contains((item as Map<String, Object?>)['identity'])) item,
      ];
      if (added.isEmpty) continue;
      final change = await mls.run({
        'op': 'add',
        'groupId': _group(chatId),
        'contacts': added,
      });
      joined = await _publish(chatId, {
        'epoch': joined,
        if (restart && !anyone) 'reset': true,
        'commit': change['commit'],
        'welcome': change['welcome'],
        'welcomeDeviceIds': [
          for (final contact in added) devices[contact['identity']],
        ],
      });
      anyone = true;
    }
    if (!anyone) {
      if (epoch == 0 || restart) {
        await mls.run({'op': 'forgetGroup', 'groupId': _group(chatId)});
        throw ChatFailure(ChatProblem.peerNotReady);
      }
      return epoch;
    }
    // The newcomers cannot read what was sent before: tell them the name.
    final known = (await _load())[chatId];
    if (known != null && known.isGroup && known.name.isNotEmpty) {
      await _transmit(
        chatId,
        joined,
        newId(),
        _groupInfo(known.name, known.nameAt, known.photo, known.description),
      );
    }
    return joined;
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
      if (!const [400, 403, 404, 409].contains(error.status)) {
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
        if (envelope['kind'] == 'removed') {
          await _removed(chats, chatId);
        } else if (envelope['kind'] == 'welcome') {
          await _join(chats, chatId, envelope['ciphertext']! as String);
        } else if (envelope['kind'] == 'due') {
          await _due(chats, chatId, envelope['ciphertext']! as String);
        } else {
          await _process(chats, chatId, envelope);
        }
      } on MlsFailure {
        // Unreadable for this device (sent before it joined, or replayed):
        // it never will be, so it is dropped.
      } on AuthFailure catch (error) {
        // A group this account is no longer in: nothing to read it with.
        if (error.status != 404) rethrow;
        chats[chatId]?.left = chats[chatId]?.isGroup ?? false;
      }
      // Saved before the server is told it may forget.
      await _save(chats);
      done.add(envelope['id']! as String);
    }
    await _post('me/envelopes/ack', {'ids': done});
    final retell = {..._retell};
    _retell.clear();
    for (final MapEntry(key: chatId, value: epoch) in retell.entries) {
      final chat = chats[chatId];
      if (chat == null) continue;
      try {
        await _transmit(
          chatId,
          epoch,
          newId(),
          _groupInfo(chat.name, chat.nameAt, chat.photo, chat.description),
        );
      } on AuthFailure {
        // The group moved on meanwhile: whoever adds next says the name.
      }
    }
    final received = {..._toAcknowledge};
    _toAcknowledge.clear();
    for (final entry in received.entries) {
      await _receipt(entry.key, 'delivered', entry.value);
    }
    return true;
  }

  /// The notice of removal, checked against what the server says now.
  Future<void> _removed(Map<String, Conversation> chats, String chatId) async {
    _conversation(chats, await _get('chats/$chatId'));
  }

  Future<void> _join(
    Map<String, Conversation> chats,
    String chatId,
    String welcome,
  ) async {
    final chat = await _get('chats/$chatId');
    final conversation = _conversation(chats, chat);
    final replaced = await _members(chatId) != null;
    if (replaced) {
      await mls.run({'op': 'forgetGroup', 'groupId': _group(chatId)});
    }
    final joined = await mls.run({'op': 'join', 'welcome': welcome});
    final allowed = [
      _userId,
      conversation.peerId,
      ...conversation.members.keys,
      // Gone, but their devices may not have been taken out yet.
      ...?(chat['formerMemberIds'] as List?),
    ];
    final strangers = (joined['members']! as List).any((member) {
      final identity = (member as Map<String, Object?>)['identity']! as String;
      return !allowed.contains(identity.split(':').first);
    });
    if (joined['groupId'] != _group(chatId) || strangers) {
      await mls.run({'op': 'forgetGroup', 'groupId': joined['groupId']});
    } else if (replaced &&
        conversation.isGroup &&
        conversation.name.isNotEmpty &&
        conversation.mayEdit(_userId)) {
      _retell[chatId] = joined['epoch']! as int;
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
      } else if (chats[chatId]?.isGroup ?? false) {
        // Someone came or went: ask who is in the group now.
        _conversation(chats, await _get('chats/$chatId'));
      }
      return;
    }
    // Who wrote it comes from the encrypted group, not from the server.
    final sender = (result['sender']! as String).split(':').first;
    var conversation =
        chats[chatId] ?? _conversation(chats, await _get('chats/$chatId'));
    if (conversation.isGroup && !conversation.members.containsKey(sender)) {
      // Someone new: ask who they are.
      conversation = _conversation(chats, await _get('chats/$chatId'));
    }
    final Object? content;
    try {
      content = jsonDecode(
        utf8.decode(base64.decode(result['plaintext']! as String)),
      );
    } on FormatException {
      return;
    }
    if (content is! Map<String, Object?>) return;
    if (content['type'] == 'scheduled') {
      final {'id': id, 'key': key, 'size': size} = {
        'id': null,
        'key': null,
        'size': null,
        ...content,
      };
      if (id is String && id.length <= 36 && key is String && size is int) {
        await _keepDueKey(id, sender, chatId, key, size);
      }
      return;
    }
    await _incoming(chats, chatId, conversation, sender, content);
  }

  /// What [sender] said in a conversation, once decrypted.
  Future<void> _incoming(
    Map<String, Conversation> chats,
    String chatId,
    Conversation conversation,
    String sender,
    Map<String, Object?> content,
  ) async {
    final type = content['type'];
    if (type != null && type != 'call') {
      if (type is String && type.startsWith('status')) {
        await _applyStatus(conversation, sender, content);
        return;
      }
      if (type == 'live') {
        await _applyLive(conversation, sender, content);
        return;
      }
      await _apply(conversation, sender, content);
      return;
    }
    final id = content['id'];
    final text = content['text'];
    if (id is! String || text is! String) return;
    // Every device holds the rule: the sender is known from the encryption.
    if (!conversation.maySend(sender)) return;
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
    MediaRef? voiceFile;
    List<int>? sound;
    String? mime;
    final voice = content['voice'];
    if (voice case {'seconds': final int length, 'file': final Object? file}
        when length > 0) {
      voiceFile = MediaRef.fromJson(file);
      if (voiceFile != null && voiceTypes.contains(voiceFile.mime)) {
        voiceSeconds = length;
      } else {
        voiceFile = null;
      }
    } else if (voice is Map<String, Object?>) {
      // Versions before 1.1.3 carry the sound inside the message.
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
    final about = content['status'];
    final media = MediaRef.fromJson(content['media']);
    final place = Place.fromJson(content['place']);
    IncomingCall? call;
    if (type == 'call') {
      final invite = content['call'];
      if (invite
          case {
            'id': final String callId,
            'key': final String key,
            'media': final String kind,
          }
          when _callId.hasMatch(callId) && _callKey.hasMatch(key)) {
        call = (chatId: chatId, id: callId, key: key, video: kind == 'video');
      } else {
        return;
      }
    }
    final message = ChatMessage(
      id: id,
      text: place == null ? text : placeLabel,
      place: place,
      card: LivingCard.received(content['card']),
      capsule: Capsule.received(content['capsule']),
      call: call == null
          ? null
          : call.video
          ? 'video'
          : 'audio',
      voiceSeconds: voiceSeconds,
      voiceFile: voiceFile,
      media: media,
      toFetch: media != null || voiceFile != null,
      preview: LinkPreview.fromJson(content['preview']),
      forwarded: content['forwarded'] == true,
      sentAt: sentAt,
      mine: sender == _userId,
      from: sender,
      replyTo: replyTo is String ? replyTo : null,
      // Quoted from this device: an answer cannot put words in my status.
      statusQuote: (await _allStatuses())
          .where((p) => p.mine && p.id == about)
          .firstOrNull
          ?.excerpt,
      expiresAt: seconds > 0 ? sentAt.add(Duration(seconds: seconds)) : null,
    );
    if (message.expired) return;
    if (sound != null) await _keepVoice(id, sound, mime!);
    conversation.messages.add(message);
    if (sender != _userId) {
      conversation.noCapture = content['noCapture'] == true;
      conversation.unread++;
      (_toAcknowledge[chatId] ??= []).add(id);
      // An old invitation, found after a while offline, no longer rings.
      if (call != null &&
          !conversation.isGroup &&
          DateTime.now().difference(sentAt) < const Duration(days: 1)) {
        _ringing.add(call);
      }
    }
  }
}

/// The members written as "@pseudo" in [text], other than this account's own
/// name, which the group does not list as a recipient.
List<String> mentionedMembers(String text, Map<String, GroupMember> members) {
  final written = {
    for (final match in RegExp(
      r'@([a-zA-Z][a-zA-Z0-9_.]{2,29})',
    ).allMatches(text))
      match.group(1)!.toLowerCase().replaceFirst(RegExp(r'[._]+$'), ''),
  };
  return [
    for (final MapEntry(:key, :value) in members.entries)
      if (written.contains(value.username.toLowerCase())) key,
  ].take(50).toList();
}
