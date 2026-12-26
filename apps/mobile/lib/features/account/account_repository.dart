import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../demo/demo_data.dart';
import '../../demo/demo_mode.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/remote_auth_repository.dart';

/// Who may see or do something.
enum Audience { everyone, contacts, nobody }

/// The settings of the API, under their names there.
class Privacy {
  const Privacy(this.values);

  static const audienceKeys = [
    'discoverableBy',
    'invitableBy',
    'avatarVisibility',
    'bioVisibility',
    'presenceVisibility',
    'storyVisibility',
  ];
  static const switchKeys = ['readReceipts', 'typingIndicator'];

  /// The protective defaults of ADR 0006.
  static const defaults = Privacy({
    'discoverableBy': 'everyone',
    'invitableBy': 'everyone',
    'avatarVisibility': 'everyone',
    'bioVisibility': 'contacts',
    'presenceVisibility': 'nobody',
    'storyVisibility': 'contacts',
    'readReceipts': false,
    'typingIndicator': false,
  });

  final Map<String, Object?> values;

  Audience audience(String key) =>
      Audience.values.asNameMap()[values[key]] ?? Audience.nobody;

  bool enabled(String key) => values[key] == true;
}

/// Someone else, as far as they let us see.
class Person {
  const Person({required this.username, required this.displayName, this.bio});

  final String username;
  final String displayName;
  final String? bio;

  static Person? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final username = json['username'];
    final name = json['displayName'];
    final bio = json['bio'];
    return username is String && name is String
        ? Person(
            username: username,
            displayName: name,
            bio: bio is String ? bio : null,
          )
        : null;
  }
}

/// Profile, privacy and directory. Calls throw [AuthFailure].
abstract interface class AccountRepository {
  Future<Account> updateProfile({
    required String displayName,
    required String username,
    required String bio,
  });

  Future<Privacy> privacy();

  Future<Privacy> setPrivacy(String key, Object value);

  Future<List<Person>> search(String prefix);

  Future<List<Person>> blocked();

  Future<void> block(String username);

  Future<void> unblock(String username);
}

class RemoteAccountRepository implements AccountRepository {
  RemoteAccountRepository(this._session);

  final RemoteAuthRepository _session;

  ApiClient get _api => _session.client;

  @override
  Future<Account> updateProfile({
    required String displayName,
    required String username,
    required String bio,
  }) async {
    final body = await _session.authorised(
      (token) => _api.patchJson(
        'me/profile',
        token: token,
        body: {'displayName': displayName, 'username': username, 'bio': bio},
      ),
    );
    return Account.fromJson(body) ??
        (throw AuthFailure(AuthFailureReason.server));
  }

  @override
  Future<Privacy> privacy() async => Privacy(
    await _session.authorised(
      (token) => _api.getJson('me/privacy', token: token),
    ),
  );

  @override
  Future<Privacy> setPrivacy(String key, Object value) async => Privacy(
    await _session.authorised(
      (token) => _api.patchJson('me/privacy', token: token, body: {key: value}),
    ),
  );

  @override
  Future<List<Person>> search(String prefix) => _people('users', {'q': prefix});

  @override
  Future<List<Person>> blocked() => _people('me/blocks');

  Future<List<Person>> _people(
    String path, [
    Map<String, String>? query,
  ]) async {
    final body = await _session.authorised(
      (token) => _api.getJson(path, query: query, token: token),
    );
    final items = body['items'];
    if (items is! List) throw AuthFailure(AuthFailureReason.server);
    return [for (final item in items) ?Person.fromJson(item)];
  }

  @override
  Future<void> block(String username) async {
    await _session.authorised(
      (token) => _api.putJson(
        'me/blocks/${Uri.encodeComponent(username)}',
        token: token,
      ),
    );
  }

  @override
  Future<void> unblock(String username) async {
    await _session.authorised(
      (token) => _api.deleteJson(
        'me/blocks/${Uri.encodeComponent(username)}',
        token: token,
      ),
    );
  }
}

/// Demo mode: everything stays in memory.
class DemoAccountRepository implements AccountRepository {
  Privacy _privacy = Privacy.defaults;
  final _blocked = <String>{};

  static final _people = [
    for (final c in Demo.contacts)
      Person(username: c.username, displayName: c.name),
  ];

  @override
  Future<Account> updateProfile({
    required String displayName,
    required String username,
    required String bio,
  }) async => Account(
    username: normalizeUsername(username),
    displayName: displayName.trim(),
    bio: bio.trim().isEmpty ? null : bio.trim(),
  );

  @override
  Future<Privacy> privacy() async => _privacy;

  @override
  Future<Privacy> setPrivacy(String key, Object value) async =>
      _privacy = Privacy({..._privacy.values, key: value});

  @override
  Future<List<Person>> search(String prefix) async => [
    for (final person in _people)
      if (person.username.startsWith(normalizeUsername(prefix)) &&
          !_blocked.contains(person.username))
        person,
  ];

  @override
  Future<List<Person>> blocked() async => [
    for (final person in _people)
      if (_blocked.contains(person.username)) person,
  ];

  @override
  Future<void> block(String username) async => _blocked.add(username);

  @override
  Future<void> unblock(String username) async => _blocked.remove(username);
}

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  if (ref.watch(demoModeProvider)) return DemoAccountRepository();
  return RemoteAccountRepository(
    ref.watch(authRepositoryProvider) as RemoteAuthRepository,
  );
});
