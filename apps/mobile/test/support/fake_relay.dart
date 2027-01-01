import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Device {
  _Device(this.user, this.id);

  final String user;
  final String id;
  String get identity => '$user:$id';
  String? key;
  final packages = <String>[];
  String? lastResort;
  final queue = <Map<String, Object?>>[];
  var revoked = false;
}

/// Stands in for the GudVib API in tests, with the same ordering rules
/// (`services/api/src/modules/chats`). Users are named after their account.
class FakeRelay {
  final _devices = <_Device>[];
  final _chats = <String, Set<String>>{};
  final _epochs = <String, int>{};

  /// Roles of the members of each group, and who left it.
  final _roles = <String, Map<String, String>>{};
  final _former = <String, Set<String>>{};

  final _settings = <String, Map<String, Object?>>{};

  /// Accounts that only accept invitations, and the invitations sent.
  final askFirst = <String>{};
  final _invited = <String, ({String chat, String from, String to})>{};
  final _seen = StringBuffer();
  var _next = 0;
  var recipientsOfLast = <String>[];

  /// Stored files as the server holds them, and who may fetch each.
  final files = <String, List<int>>{};
  final _sharedWith = <String, Set<String>>{};

  /// Who said they have each file.
  final received = <String, Set<String>>{};

  /// For each message sent, whether phones may be told of it.
  final announced = <bool>[];

  /// Accounts told that a status of theirs was shared again.
  final shared = <String>[];
  final _owners = <String, String>{};

  /// Accounts whose device has no network.
  final down = <String>{};

  /// Accounts whose network answers nothing until completed.
  final stalled = <String, Completer<void>>{};

  /// Time capsules waiting, and whether their date has come for the server.
  final capsules = <String, ({String chat, String user, String sealed})>{};
  var due = false;

  /// Every request body received.
  String get everything => _seen.toString();

  int get waiting => _devices
      .where((d) => !d.revoked)
      .fold(0, (sum, d) => sum + d.queue.length);

  void revoke(String identity) =>
      _devices.firstWhere((d) => d.identity == identity).revoked = true;

  List<_Device> _of(String chat) => [
    for (final d in _devices)
      if (!d.revoked && d.key != null && _chats[chat]!.contains(d.user)) d,
  ];

  MockClient client(String user) {
    _Device? device;
    return MockClient((request) async {
      await stalled[user]?.future;
      if (down.contains(user)) throw http.ClientException('offline');
      final path = request.url.path.replaceFirst('/v1/', '').split('/');
      http.Response ok(Object? value) => http.Response(jsonEncode(value), 200);
      // The links to the storage carry bytes, not JSON.
      if (path.join('/').startsWith('media/content/')) {
        if (request.method == 'PUT') {
          files[path[2]] = request.bodyBytes;
          return http.Response('', 200);
        }
        final file = files[path[2]];
        return file == null
            ? http.Response('', 404)
            : http.Response.bytes(file, 200);
      }
      final body = request.body.isEmpty
          ? <String, Object?>{}
          : jsonDecode(request.body) as Map<String, Object?>;
      _seen.write(request.body);

      if (path.join('/') == 'auth/google') {
        device = _Device(user, 'd${_next++}');
        _devices.add(device!);
        return ok({
          'accessToken': 'a',
          'refreshToken': 'r',
          'deviceId': device!.id,
        });
      }
      final me = device!;
      if (path.length == 3 && path[0] == 'chats' && path[2] == 'capsules') {
        final id = '00000000-0000-4000-9000-${'${_next++}'.padLeft(12, '0')}';
        capsules[id] = (
          chat: path[1],
          user: user,
          sealed: body['sealed']! as String,
        );
        return http.Response(jsonEncode({'id': id}), 201);
      }
      if (path.first == 'capsules') {
        final capsule = capsules[path[1]];
        if (capsule == null || !_chats[capsule.chat]!.contains(user)) {
          return http.Response('{}', 404);
        }
        if (request.method == 'DELETE') {
          if (due || capsule.user != user) return http.Response('{}', 404);
          capsules.remove(path[1]);
          return http.Response('', 204);
        }
        return ok({'locked': !due, 'sealed': due ? capsule.sealed : null});
      }
      if (path.first == 'media') {
        if (path.length == 1) {
          final id = '00000000-0000-4000-8000-${'${_next++}'.padLeft(12, '0')}';
          _owners[id] = user;
          return ok({'id': id, 'url': 'media/content/$id'});
        }
        final id = path[1];
        if (path.length == 3 && path[2] == 'received') {
          (received[id] ??= {}).add(user);
          return http.Response('', 204);
        }
        if (path.length == 3) {
          _sharedWith[id] = {...(body['chatIds']! as List).cast<String>()};
          return http.Response('', 204);
        }
        final allowed =
            _owners[id] == user ||
            (_sharedWith[id] ?? {}).any((c) => _chats[c]!.contains(user));
        if (!allowed || files[id] == null) return http.Response('{}', 404);
        if (request.method == 'DELETE') {
          files.remove(id);
          return http.Response('', 204);
        }
        return ok({'url': 'media/content/$id'});
      }
      if (path.join('/') == 'me/device/keys') {
        if (request.method == 'PUT') {
          me.key = body['identityKey']! as String;
          me.packages.addAll((body['keyPackages']! as List).cast<String>());
          me.lastResort = body['lastResort'] as String? ?? me.lastResort;
        }
        return ok({
          'identity': me.identity,
          'published': me.key != null,
          'available': me.packages.length,
          'hasLastResort': me.lastResort != null,
        });
      }
      if (path.join('/') == 'me/envelopes') return ok({'items': me.queue});
      if (path.join('/') == 'me/envelopes/wait') {
        return ok({'waiting': me.queue.isNotEmpty, 'typing': <String>[]});
      }
      if (path.join('/') == 'me/envelopes/ack') {
        final ids = (body['ids']! as List).toSet();
        me.queue.removeWhere((e) => ids.contains(e['id']));
        return ok({});
      }
      if (path.join('/') == 'chats/direct') {
        final peer = body['username']! as String;
        final id = 'chat-${([user, peer]..sort()).join('-')}';
        _chats[id] = {user, peer};
        return ok(_chat(user, id));
      }
      if (path.join('/') == 'chats/group') {
        final id = 'group-${_next++}';
        final others = (body['usernames']! as List).cast<String>();
        final direct = others.where((o) => !askFirst.contains(o));
        _roles[id] = {user: 'owner', for (final o in direct) o: 'member'};
        _chats[id] = {user, ...direct};
        for (final o in others.where(askFirst.contains)) {
          _invited['invite-${_next++}'] = (chat: id, from: user, to: o);
        }
        return ok(_chat(user, id));
      }
      if (path.join('/').startsWith('me/invitations')) {
        if (path.length == 2) {
          return ok({
            'items': [
              for (final MapEntry(:key, :value) in _invited.entries)
                if (value.to == user)
                  {
                    'id': key,
                    'chatId': value.chat,
                    'inviter': {
                      'userId': value.from,
                      'username': value.from,
                      'displayName': value.from,
                    },
                  },
            ],
          });
        }
        final invitation = _invited.remove(path[2])!;
        if (path[3] == 'decline') return http.Response('', 204);
        _chats[invitation.chat]!.add(user);
        _roles[invitation.chat]![user] = 'member';
        return ok(_chat(user, invitation.chat));
      }
      final chat = path[1];
      if (!_chats[chat]!.contains(user)) return http.Response('{}', 404);
      if (path.length == 2) return ok(_chat(user, chat));
      switch (path[2]) {
        case 'settings':
          _settings[chat] = body;
          return ok(_chat(user, chat));
        case 'members' when path.length == 3:
          final name = body['username']! as String;
          _chats[chat]!.add(name);
          _former[chat]?.remove(name);
          _roles[chat]![name] = 'member';
          return ok(_chat(user, chat));
        case 'members' when path.length == 4:
          final gone = _of(chat).where((d) => d.user == path[3]).toList();
          _leave(chat, path[3]);
          for (final d in gone) {
            d.queue.removeWhere((e) => e['chatId'] == chat);
            _queue(d, chat, 'removed', 'AA==');
          }
          return ok(_chat(user, chat));
        case 'members':
          _roles[chat]![path[3]] = body['role']! as String;
          return ok(_chat(user, chat));
        case 'leave':
          _leave(chat, user);
          return http.Response('', 204);
        case 'key-packages':
          final ids = (body['deviceIds']! as List).toSet();
          return ok({
            'items': [
              for (final d in _of(chat))
                if (ids.contains(d.id))
                  {
                    'identity': d.identity,
                    'signatureKey': d.key,
                    'data': d.packages.removeAt(0),
                  },
            ],
          });
        case 'commits':
          final epoch = _epochs[chat] ?? 0;
          if (body['epoch'] != epoch) return http.Response('{}', 409);
          final reset = body['reset'] == true;
          final next = reset ? 1 : epoch + 1;
          _epochs[chat] = next;
          final welcomed = (body['welcomeDeviceIds'] as List? ?? const [])
              .toSet();
          for (final d in _of(chat)) {
            if (d == me) continue;
            final welcome = welcomed.contains(d.id);
            _queue(
              d,
              chat,
              welcome ? 'welcome' : 'commit',
              body[welcome ? 'welcome' : 'commit']! as String,
            );
          }
          return ok({'epoch': next});
        default:
          if (body['epoch'] != (_epochs[chat] ?? 0)) {
            return http.Response('{}', 409);
          }
          final others = _of(chat).where((d) => d != me).toList();
          recipientsOfLast = [for (final d in others) d.identity];
          for (final d in others) {
            _queue(d, chat, 'message', body['ciphertext']! as String);
          }
          announced.add(body['notify'] == true);
          if (body['shared'] case final String author) shared.add(author);
          return ok({});
      }
    });
  }

  void _leave(String chat, String user) {
    _chats[chat]!.remove(user);
    _roles[chat]!.remove(user);
    (_former[chat] ??= {}).add(user);
  }

  void _queue(_Device to, String chat, String kind, String ciphertext) =>
      to.queue.add({
        'id': 'e${_next++}',
        'chatId': chat,
        'kind': kind,
        'ciphertext': ciphertext,
      });

  Map<String, Object?> _chat(String user, String id) {
    final devices = [
      for (final d in _of(id))
        {'deviceId': d.id, 'identity': d.identity, 'signatureKey': d.key},
    ];
    final roles = _roles[id];
    if (roles != null) {
      return {
        'id': id,
        'kind': 'group',
        'epoch': _epochs[id] ?? 0,
        'members': [
          for (final MapEntry(:key, :value) in roles.entries)
            {'userId': key, 'username': key, 'displayName': key, 'role': value},
        ],
        'formerMemberIds': [...?_former[id]],
        'settings':
            _settings[id] ??
            {
              'membersCanSend': true,
              'membersCanAdd': false,
              'membersCanEdit': false,
            },
        'invited': [
          for (final value in _invited.values)
            if (value.chat == id)
              {
                'userId': value.to,
                'username': value.to,
                'displayName': value.to,
              },
        ],
        'devices': devices,
      };
    }
    final peer = _chats[id]!.firstWhere((u) => u != user);
    return {
      'id': id,
      'epoch': _epochs[id] ?? 0,
      'peer': {'userId': peer, 'username': peer, 'displayName': peer},
      'devices': devices,
    };
  }
}
