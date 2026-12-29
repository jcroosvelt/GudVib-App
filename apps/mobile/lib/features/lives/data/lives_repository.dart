// Broadcasts on the media server. The server says who may enter; the key that
// encrypts sound and picture travels only in encrypted messages.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/remote_auth_repository.dart';
import '../../chats/chats_controller.dart';
import 'live_invite.dart';

typedef LiveAccess = ({String id, String url, String token});
typedef OnAir = ({String id, String hostId, DateTime startedAt});

/// A broadcast one was told about, still on air.
typedef LiveNow = ({LiveInvite invite, DateTime startedAt});

class LivesRepository {
  LivesRepository(this._client, this._auth);

  final ApiClient _client;
  final RemoteAuthRepository _auth;

  Future<Object?> _post(String path, [Map<String, Object?>? body]) => _auth
      .authorised((token) => _client.postJson(path, token: token, body: body));

  Future<LiveAccess> _access(String path, [Map<String, Object?>? body]) async =>
      switch (await _post(path, body)) {
        {
          'id': final String id,
          'url': final String url,
          'token': final String token,
        } =>
          (id: id, url: url, token: token),
        _ => throw ApiFailure(200),
      };

  Future<LiveAccess> start({required bool video}) =>
      _access('lives', {'video': video});

  Future<LiveAccess> watch(String id) => _access('lives/$id/watch');

  /// Lets these accounts in, and tells their closed phones.
  Future<void> announce(String id, List<String> userIds) async {
    for (var from = 0; from < userIds.length; from += 1000) {
      await _post('lives/$id/announce', {
        'userIds': userIds.skip(from).take(1000).toList(),
      });
    }
  }

  /// The host brings someone up, or takes them off.
  Future<void> stage(String id, String identity, bool on) =>
      _post('lives/$id/stage', {'identity': identity, 'on': on});

  Future<void> ping(String id) => _post('lives/$id/ping');

  Future<void> end(String id) => _post('lives/$id/end');

  Future<List<OnAir>> onAir() async {
    final body = await _auth.authorised(
      (token) => _client.getJson('lives', token: token),
    );
    return switch (body) {
      {'lives': final List<Object?> lives} => [
        for (final item in lives)
          if (item case {
            'id': final String id,
            'hostId': final String hostId,
            'startedAt': final String startedAt,
          })
            (
              id: id,
              hostId: hostId,
              startedAt:
                  DateTime.tryParse(startedAt)?.toLocal() ?? DateTime.now(),
            ),
      ],
      _ => throw ApiFailure(200),
    };
  }
}

/// Null without a server, such as in the demo.
final livesRepositoryProvider = Provider<LivesRepository?>((ref) {
  final client = ref.watch(apiClientProvider);
  final auth = ref.watch(authRepositoryProvider);
  return client != null && auth is RemoteAuthRepository
      ? LivesRepository(client, auth)
      : null;
});

/// How often the server is asked which broadcasts go on, while some may.
const liveRefresh = Duration(seconds: 20);

final liveNowProvider = FutureProvider.autoDispose<List<LiveNow>>((ref) async {
  final repository = ref.watch(livesRepositoryProvider);
  // Asked again when an announcement arrives.
  ref.watch(chatsProvider.select((s) => s.lives.map((l) => l.id).join(',')));
  final invites = ref.read(chatsProvider).lives;
  if (repository == null || invites.isEmpty) return const [];
  final again = Timer(liveRefresh, ref.invalidateSelf);
  ref.onDispose(again.cancel);
  return [
    for (final live in await repository.onAir())
      for (final invite in invites)
        if (invite.id == live.id && invite.author == live.hostId)
          (invite: invite, startedAt: live.startedAt),
  ];
});
