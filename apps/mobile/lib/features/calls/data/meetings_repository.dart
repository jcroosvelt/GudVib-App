// Meetings on the media server. The server gives the right to enter; the key
// that encrypts audio and video travels only inside the invitation.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/remote_auth_repository.dart';

/// What one person sends another: the meeting code, then the key after `#`.
class MeetingInvite {
  const MeetingInvite(this.code, this.key);

  /// With a new 256-bit key, drawn on this device.
  factory MeetingInvite.newFor(String code) {
    final random = Random.secure();
    final bytes = List.generate(32, (_) => random.nextInt(256));
    return MeetingInvite(code, base64Url.encode(bytes).replaceAll('=', ''));
  }

  static final _format = RegExp(
    r'^([a-z]{3}-[a-z]{4}-[a-z]{3})#([A-Za-z0-9_-]{43})$',
  );

  static MeetingInvite? parse(String text) {
    final match = _format.firstMatch(text.trim());
    return match == null ? null : MeetingInvite(match[1]!, match[2]!);
  }

  final String code;
  final String key;

  String get text => '$code#$key';
}

typedef MeetingAccess = ({String url, String token, bool host});

class MeetingsRepository {
  MeetingsRepository(this._client, this._auth);

  final ApiClient _client;
  final RemoteAuthRepository _auth;

  Future<MeetingInvite> create() async {
    final body = await _auth.authorised(
      (token) => _client.postJson('meetings', token: token),
    );
    return switch (body) {
      {'code': final String code} => MeetingInvite.newFor(code),
      _ => throw ApiFailure(200),
    };
  }

  /// Only the code is sent: the key stays here.
  Future<MeetingAccess> join(MeetingInvite invite) async {
    final body = await _auth.authorised(
      (token) => _client.postJson('meetings/${invite.code}/join', token: token),
    );
    return switch (body) {
      {
        'url': final String url,
        'token': final String token,
        'host': final bool host,
      } =>
        (url: url, token: token, host: host),
      _ => throw ApiFailure(200),
    };
  }

  /// Host only: ends the meeting for everyone.
  Future<void> end(String code) => _auth.authorised(
    (token) => _client.postJson('meetings/$code/end', token: token),
  );

  /// Host only: puts a participant out for good.
  Future<void> remove(String code, String identity) => _auth.authorised(
    (token) => _client.postJson(
      'meetings/$code/remove',
      token: token,
      body: {'deviceId': identity},
    ),
  );
}

/// Null without a server, such as in the demo.
final meetingsRepositoryProvider = Provider<MeetingsRepository?>((ref) {
  final client = ref.watch(apiClientProvider);
  final auth = ref.watch(authRepositoryProvider);
  return client != null && auth is RemoteAuthRepository
      ? MeetingsRepository(client, auth)
      : null;
});
