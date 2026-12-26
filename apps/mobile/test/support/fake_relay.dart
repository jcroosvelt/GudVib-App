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
  final _seen = StringBuffer();
  var _next = 0;
  var recipientsOfLast = <String>[];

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
      final path = request.url.path.replaceFirst('/v1/', '').split('/');
      final body = request.body.isEmpty
          ? <String, Object?>{}
          : jsonDecode(request.body) as Map<String, Object?>;
      _seen.write(request.body);
      http.Response ok(Object? value) => http.Response(jsonEncode(value), 200);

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
      final chat = path[1];
      if (path.length == 2) return ok(_chat(user, chat));
      switch (path[2]) {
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
          _epochs[chat] = epoch + 1;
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
          return ok({'epoch': epoch + 1});
        default:
          if (body['epoch'] != (_epochs[chat] ?? 0)) {
            return http.Response('{}', 409);
          }
          final others = _of(chat).where((d) => d != me).toList();
          recipientsOfLast = [for (final d in others) d.identity];
          for (final d in others) {
            _queue(d, chat, 'message', body['ciphertext']! as String);
          }
          return ok({});
      }
    });
  }

  void _queue(_Device to, String chat, String kind, String ciphertext) =>
      to.queue.add({
        'id': 'e${_next++}',
        'chatId': chat,
        'kind': kind,
        'ciphertext': ciphertext,
      });

  Map<String, Object?> _chat(String user, String id) {
    final peer = _chats[id]!.firstWhere((u) => u != user);
    return {
      'id': id,
      'epoch': _epochs[id] ?? 0,
      'peer': {'userId': peer, 'username': peer, 'displayName': peer},
      'devices': [
        for (final d in _of(id))
          {'deviceId': d.id, 'identity': d.identity, 'signatureKey': d.key},
      ],
    };
  }
}
