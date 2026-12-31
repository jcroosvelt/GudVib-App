// One-to-one calls. The server rings and gives the right to enter; the key that
// encrypts audio and video travels only in an encrypted message of the chat.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/remote_auth_repository.dart';

typedef CallAccess = ({String id, String url, String token});

/// A call someone is ringing this device about.
/// A call whose "Answer" was touched on its notification: taken as soon as it
/// shows.
String? answerAtOnce;

typedef IncomingCall = ({String chatId, String id, String key, bool video});

class CallRecord {
  const CallRecord({
    required this.id,
    required this.chatId,
    required this.username,
    required this.displayName,
    required this.video,
    required this.outgoing,
    required this.state,
    required this.startedAt,
    this.seconds,
  });

  static CallRecord? fromJson(Object? json) => switch (json) {
    {
      'id': final String id,
      'chatId': final String chatId,
      'username': final String username,
      'displayName': final String displayName,
      'media': final String media,
      'outgoing': final bool outgoing,
      'state': final String state,
      'startedAt': final String startedAt,
    } =>
      CallRecord(
        id: id,
        chatId: chatId,
        username: username,
        displayName: displayName,
        video: media == 'video',
        outgoing: outgoing,
        state: state,
        startedAt: DateTime.tryParse(startedAt)?.toLocal() ?? DateTime.now(),
        seconds: json['seconds'] as int?,
      ),
    _ => null,
  };

  final String id;
  final String chatId;
  final String username;
  final String displayName;
  final bool video;
  final bool outgoing;

  /// ringing, ongoing, ended, missed or declined.
  final String state;
  final DateTime startedAt;
  final int? seconds;
}

/// A new 256-bit key for one call, as the media encryption takes it.
String newCallKey() {
  final random = Random.secure();
  final bytes = List.generate(32, (_) => random.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

class CallsRepository {
  CallsRepository(this._client, this._auth);

  final ApiClient _client;
  final RemoteAuthRepository _auth;

  Future<CallAccess> _access(String path, [Map<String, Object?>? body]) async {
    final answer = await _auth.authorised(
      (token) => _client.postJson(path, token: token, body: body),
    );
    return switch (answer) {
      {
        'id': final String id,
        'url': final String url,
        'token': final String token,
      } =>
        (id: id, url: url, token: token),
      _ => throw ApiFailure(200),
    };
  }

  Future<CallAccess> start(String chatId, {required bool video}) =>
      _access('calls', {'chatId': chatId, 'media': video ? 'video' : 'audio'});

  Future<CallAccess> answer(String id) => _access('calls/$id/answer');

  Future<void> decline(String id) => _auth.authorised(
    (token) => _client.postJson('calls/$id/decline', token: token),
  );

  Future<void> end(String id) => _auth.authorised(
    (token) => _client.postJson('calls/$id/end', token: token),
  );

  Future<CallRecord> get(String id) async {
    final body = await _auth.authorised(
      (token) => _client.getJson('calls/$id', token: token),
    );
    return CallRecord.fromJson(body) ?? (throw ApiFailure(200));
  }

  Future<List<CallRecord>> history() async {
    final body = await _auth.cached(
      'calls',
      (token) => _client.getJson('calls', token: token),
    );
    return switch (body) {
      {'items': final List<Object?> items} => [
        for (final item in items) ?CallRecord.fromJson(item),
      ],
      _ => throw ApiFailure(200),
    };
  }
}

/// Null without a server, such as in the demo.
final callsRepositoryProvider = Provider<CallsRepository?>((ref) {
  final client = ref.watch(apiClientProvider);
  final auth = ref.watch(authRepositoryProvider);
  return client != null && auth is RemoteAuthRepository
      ? CallsRepository(client, auth)
      : null;
});

class IncomingCalls extends Notifier<IncomingCall?> {
  @override
  IncomingCall? build() => null;

  void ring(IncomingCall call) => state = call;
}

/// The last call this device was told about.
final incomingCallProvider = NotifierProvider<IncomingCalls, IncomingCall?>(
  IncomingCalls.new,
);

final callHistoryProvider = FutureProvider.autoDispose<List<CallRecord>>(
  (ref) async =>
      await ref.watch(callsRepositoryProvider)?.history() ?? const [],
  retry: (_, _) => null,
);
