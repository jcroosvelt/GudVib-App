import 'dart:convert';
import 'dart:typed_data';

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
  static const switchKeys = [
    'readReceipts',
    'typingIndicator',
    'profileCapture',
  ];

  /// The protective defaults of ADR 0006.
  static const defaults = Privacy({
    'discoverableBy': 'everyone',
    'invitableBy': 'everyone',
    'avatarVisibility': 'everyone',
    'bioVisibility': 'contacts',
    'presenceVisibility': 'contacts',
    'storyVisibility': 'contacts',
    'readReceipts': true,
    'typingIndicator': true,
    'profileCapture': true,
  });

  final Map<String, Object?> values;

  Audience audience(String key) =>
      Audience.values.asNameMap()[values[key]] ?? Audience.nobody;

  bool enabled(String key) => values[key] == true;
}

/// Someone else, as far as they let us see.
class Person {
  const Person({
    required this.username,
    required this.displayName,
    this.bio,
    this.captureAllowed = true,
    this.link = 'none',
    this.details = const Details(),
    this.likes = 0,
    this.liked = false,
  });

  /// How many like this profile, and whether I do.
  final int likes;
  final bool liked;

  /// What they chose to show to their connections.
  final Details details;

  final String username;
  final String displayName;
  final String? bio;

  /// Whether they let their profile be captured.
  final bool captureAllowed;

  /// `none`, `sent`, `received` or `accepted`: only the last may communicate.
  final String link;

  bool get accepted => link == 'accepted';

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
            captureAllowed: json['captureAllowed'] != false,
            link: json['link'] as String? ?? 'none',
            likes: json['likes'] as int? ?? 0,
            liked: json['liked'] == true,
            details: json['details'] is Map<String, Object?>
                ? Details.fromJson(json['details']! as Map<String, Object?>)
                : const Details(),
          )
        : null;
  }
}

/// A device signed in to the account.
class Device {
  const Device({
    required this.id,
    required this.platform,
    required this.current,
    this.lastActiveOn,
  });

  final String id;
  final String platform;
  final bool current;

  /// `AAAA-MM-JJ`: the server keeps no time of day.
  final String? lastActiveOn;

  static Device? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final platform = json['platform'];
    final day = json['lastActiveOn'];
    return id is String && platform is String
        ? Device(
            id: id,
            platform: platform,
            current: json['current'] == true,
            lastActiveOn: day is String ? day : null,
          )
        : null;
  }
}

class SecurityEvent {
  const SecurityEvent(this.code, this.at);

  final String code;
  final DateTime at;

  static SecurityEvent? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final code = json['code'];
    final at = DateTime.tryParse('${json['at']}');
    return code is String && at != null ? SecurityEvent(code, at) : null;
  }
}

/// What only the owner of the account sees. Empty strings are unset.
class Details {
  const Details({
    this.firstName = '',
    this.lastName = '',
    this.birthDate = '',
    this.contactEmail = '',
    this.city = '',
    this.situation = '',
    this.phone,
    this.phoneEnd = '',
    this.shown = allDetails,
  });

  static const situations = ['single', 'relationship', 'married', 'other'];

  /// Those a profile may show; all of them, unless hidden.
  static const allDetails = {
    'firstName',
    'lastName',
    'birthDate',
    'contactEmail',
    'city',
    'situation',
  };

  factory Details.fromJson(Map<String, Object?> json) {
    String read(String key) => json[key] is String ? json[key]! as String : '';
    return Details(
      firstName: read('firstName'),
      lastName: read('lastName'),
      birthDate: read('birthDate'),
      contactEmail: read('contactEmail'),
      city: read('city'),
      situation: read('situation'),
      phoneEnd: read('phoneEnd'),
      shown: {...(json['shown'] as List? ?? const []).whereType<String>()},
    );
  }

  final String firstName;
  final String lastName;

  /// `AAAA-MM-JJ`.
  final String birthDate;
  final String contactEmail;
  final String city;
  final String situation;

  /// The fields the accepted connections see on the profile.
  final Set<String> shown;

  /// A new number to save, empty to remove it, null to leave it as it is.
  final String? phone;

  /// The last two digits of the saved number; the number itself is not kept.
  final String phoneEnd;

  /// The phone number is only sent when given.
  Details copyWith({
    String? firstName,
    String? lastName,
    String? birthDate,
    String? contactEmail,
    String? city,
    String? situation,
    String? phone,
    Set<String>? shown,
  }) => Details(
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    birthDate: birthDate ?? this.birthDate,
    contactEmail: contactEmail ?? this.contactEmail,
    city: city ?? this.city,
    situation: situation ?? this.situation,
    phone: phone,
    phoneEnd: phoneEnd,
    shown: shown ?? this.shown,
  );

  Map<String, Object> toJson() => {
    'firstName': firstName,
    'lastName': lastName,
    'birthDate': birthDate,
    'contactEmail': contactEmail,
    'city': city,
    'situation': situation,
    'phone': ?phone,
    'shown': shown.toList(),
  };
}

/// Someone on GudVib this account keeps, or talks with.
class Contact {
  const Contact(this.username, this.displayName, {this.saved = false});

  final String username;
  final String displayName;
  final bool saved;

  static Contact? fromJson(Object? json) {
    if (json case {'username': final String u, 'displayName': final String n}) {
      return Contact(u, n, saved: (json as Map)['saved'] == true);
    }
    return null;
  }
}

/// Profile, privacy, directory and devices. Calls throw [AuthFailure].
abstract interface class AccountRepository {
  Future<Details> details();

  Future<Details> saveDetails(Details details);

  /// Null when there is none, or when its owner keeps it from us.
  Future<Uint8List?> avatar(String username);

  Future<void> saveAvatar(Uint8List jpeg);

  Future<void> removeAvatar();

  Future<List<Contact>> contacts();

  /// Those waiting for this account's answer.
  Future<List<Contact>> requests();

  Future<void> addContact(String username);

  Future<void> removeContact(String username);

  Future<void> support(String category, String message);

  Future<void> report(String username, String reason, String details);

  Future<Account> updateProfile({
    required String displayName,
    required String username,
    required String bio,
  });

  Future<Account> setNameColor(int colour);

  Future<Privacy> privacy();

  Future<Privacy> setPrivacy(String key, Object value);

  Future<List<Person>> search(String prefix);

  Future<List<Person>> blocked();

  /// The public profile of one account, null when it cannot be seen.
  Future<Person?> person(String username);

  Future<void> like(String username, {required bool liked});

  Future<int> myLikes();

  Future<void> block(String username);

  Future<void> unblock(String username);

  Future<List<Device>> devices();

  Future<void> revokeDevice(String id);

  Future<void> revokeOtherDevices();

  Future<List<SecurityEvent>> securityEvents();

  /// Everything the server holds about the account.
  Future<Map<String, Object?>> exportData();

  /// For good. Throws [AuthFailure] when the name or the code is refused.
  Future<void> deleteAccount({required String username, String? pin});
}

class RemoteAccountRepository implements AccountRepository {
  RemoteAccountRepository(this._session);

  final RemoteAuthRepository _session;

  ApiClient get _api => _session.client;

  @override
  Future<Details> details() async => Details.fromJson(
    await _session.cached(
      'details',
      (token) => _api.getJson('me/details', token: token),
    ),
  );

  @override
  Future<Details> saveDetails(Details details) async => Details.fromJson(
    await _session.authorised(
      (token) =>
          _api.putJson('me/details', token: token, body: details.toJson()),
    ),
  );

  @override
  Future<Uint8List?> avatar(String username) async {
    try {
      final body = await _session.authorised(
        (token) => _api.getJson(
          'users/${Uri.encodeComponent(username)}/avatar',
          token: token,
        ),
      );
      final image = body['image'];
      return image is String ? base64.decode(image) : null;
    } on AuthFailure catch (error) {
      if (error.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<void> saveAvatar(Uint8List jpeg) async {
    await _session.authorised(
      (token) => _api.putJson(
        'me/avatar',
        token: token,
        body: {'image': base64.encode(jpeg)},
      ),
    );
  }

  @override
  Future<void> removeAvatar() async {
    await _session.authorised(
      (token) => _api.deleteJson('me/avatar', token: token),
    );
  }

  @override
  Future<List<Contact>> contacts() async => [
    for (final item in await _items('me/contacts')) ?Contact.fromJson(item),
  ];

  @override
  Future<List<Contact>> requests() async => [
    for (final item in await _items('me/requests')) ?Contact.fromJson(item),
  ];

  /// Who accepted a request of mine lately, for the notification saying so.
  Future<List<Contact>> accepted() async => [
    for (final item in await _items('me/accepted')) ?Contact.fromJson(item),
  ];

  @override
  Future<void> addContact(String username) async {
    await _session.authorised(
      (token) => _api.putJson(
        'me/contacts/${Uri.encodeComponent(username)}',
        token: token,
      ),
    );
  }

  @override
  Future<void> removeContact(String username) async {
    await _session.authorised(
      (token) => _api.deleteJson(
        'me/contacts/${Uri.encodeComponent(username)}',
        token: token,
      ),
    );
  }

  @override
  Future<void> support(String category, String message) async {
    await _session.authorised(
      (token) => _api.postJson(
        'support',
        token: token,
        body: {'category': category, 'message': message},
      ),
    );
  }

  @override
  Future<void> report(String username, String reason, String details) async {
    await _session.authorised(
      (token) => _api.postJson(
        'users/${Uri.encodeComponent(username)}/report',
        token: token,
        body: {'reason': reason, 'details': details},
      ),
    );
  }

  @override
  Future<Map<String, Object?>> exportData() =>
      _session.authorised((token) => _api.getJson('me/export', token: token));

  @override
  Future<void> deleteAccount({required String username, String? pin}) async {
    await _session.authorised(
      (token) => _api.postJson(
        'me/delete',
        token: token,
        body: {'username': username, 'pin': ?pin},
      ),
    );
  }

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
    final account =
        Account.fromJson(body) ?? (throw AuthFailure(AuthFailureReason.server));
    await _session.remember(account);
    return account;
  }

  @override
  Future<Account> setNameColor(int colour) async {
    final body = await _session.authorised(
      (token) => _api.patchJson(
        'me/profile',
        token: token,
        body: {'nameColor': colour},
      ),
    );
    final account =
        Account.fromJson(body) ?? (throw AuthFailure(AuthFailureReason.server));
    await _session.remember(account);
    return account;
  }

  @override
  Future<Privacy> privacy() async => Privacy(
    await _session.cached(
      'privacy',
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
  Future<List<Person>> search(String query) async {
    // Sent in the body: an address or a number must not end up in a URL.
    final body = await _session.authorised(
      (token) =>
          _api.postJson('users/lookup', body: {'query': query}, token: token),
    );
    return [
      for (final item in body['items'] as List? ?? const [])
        ?Person.fromJson(item),
    ];
  }

  @override
  Future<Person?> person(String username) async => Person.fromJson(
    await _session.authorised(
      (token) =>
          _api.getJson('users/${Uri.encodeComponent(username)}', token: token),
    ),
  );

  @override
  Future<List<Person>> blocked() => _people('me/blocks');

  Future<List<Person>> _people(
    String path, [
    Map<String, String>? query,
  ]) async => [
    for (final item in await _items(path, query)) ?Person.fromJson(item),
  ];

  Future<List<Object?>> _items(
    String path, [
    Map<String, String>? query,
  ]) async {
    Future<Map<String, Object?>> ask(String token) =>
        _api.getJson(path, query: query, token: token);
    // The people one talks with stay readable without a network.
    final body = path == 'me/contacts' || path == 'me/requests'
        ? await _session.cached(path, ask)
        : await _session.authorised(ask);
    final items = body['items'];
    if (items is! List) throw AuthFailure(AuthFailureReason.server);
    return items;
  }

  @override
  Future<List<Device>> devices() async => [
    for (final item in await _items('me/devices')) ?Device.fromJson(item),
  ];

  @override
  Future<void> revokeDevice(String id) async {
    await _session.authorised(
      (token) => _api.deleteJson(
        'me/devices/${Uri.encodeComponent(id)}',
        token: token,
      ),
    );
  }

  @override
  Future<void> revokeOtherDevices() async {
    await _session.authorised(
      (token) => _api.postJson('me/devices/revoke-others', token: token),
    );
  }

  @override
  Future<List<SecurityEvent>> securityEvents() async => [
    for (final item in await _items('me/security-events'))
      ?SecurityEvent.fromJson(item),
  ];

  @override
  Future<void> like(String username, {required bool liked}) async {
    final path = 'me/likes/${Uri.encodeComponent(username)}';
    await _session.authorised(
      (token) => liked
          ? _api.putJson(path, token: token)
          : _api.deleteJson(path, token: token),
    );
  }

  @override
  Future<int> myLikes() async {
    final json = await _session.authorised(
      (token) => _api.getJson('me/likes', token: token),
    );
    return (json as Map<String, Object?>?)?['likes'] as int? ?? 0;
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
  var _details = const Details(city: 'Jacmel, Haïti');
  Uint8List? _avatar;
  final _saved = <String>{};

  @override
  Future<Details> details() async => _details;

  @override
  Future<Details> saveDetails(Details details) async => _details = details;

  @override
  Future<Uint8List?> avatar(String username) async => _avatar;

  @override
  Future<void> saveAvatar(Uint8List jpeg) async => _avatar = jpeg;

  @override
  Future<void> removeAvatar() async => _avatar = null;

  @override
  Future<List<Contact>> contacts() async => [
    for (final c in Demo.contacts)
      if (!_blocked.contains(c.username))
        Contact(c.username, c.name, saved: _saved.contains(c.username)),
  ];

  @override
  Future<List<Contact>> requests() async => const [];

  @override
  Future<void> addContact(String username) async => _saved.add(username);

  @override
  Future<void> removeContact(String username) async => _saved.remove(username);

  @override
  Future<void> support(String category, String message) async {}

  @override
  Future<void> report(String username, String reason, String details) async {}

  Privacy _privacy = Privacy.defaults;
  final _blocked = <String>{};
  final _devices = [
    const Device(
      id: 'this',
      platform: 'android',
      current: true,
      lastActiveOn: '2026-12-26',
    ),
    const Device(
      id: 'other',
      platform: 'web',
      current: false,
      lastActiveOn: '2026-12-20',
    ),
  ];

  static final _people = [
    for (final c in Demo.contacts)
      Person(username: c.username, displayName: c.name, link: 'accepted'),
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
  Future<Account> setNameColor(int colour) async =>
      Account(username: 'demo', displayName: 'GudVib', nameColor: colour);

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
  Future<Person?> person(String username) async =>
      _people.where((p) => p.username == username).firstOrNull;

  @override
  Future<List<Person>> blocked() async => [
    for (final person in _people)
      if (_blocked.contains(person.username)) person,
  ];

  @override
  Future<void> like(String username, {required bool liked}) async {}

  @override
  Future<int> myLikes() async => 0;

  @override
  Future<void> block(String username) async => _blocked.add(username);

  @override
  Future<void> unblock(String username) async => _blocked.remove(username);

  @override
  Future<List<Device>> devices() async => [..._devices];

  @override
  Future<void> revokeDevice(String id) async =>
      _devices.removeWhere((d) => d.id == id);

  @override
  Future<void> revokeOtherDevices() async =>
      _devices.removeWhere((d) => !d.current);

  @override
  Future<Map<String, Object?>> exportData() async => {
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'data': {'mode': 'demo'},
  };

  @override
  Future<void> deleteAccount({required String username, String? pin}) async {}

  @override
  Future<List<SecurityEvent>> securityEvents() async => [
    SecurityEvent('auth.signed_in', DateTime.utc(2026, 12, 26, 9, 15)),
    SecurityEvent('device.added', DateTime.utc(2026, 12, 20, 18, 2)),
  ];
}

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  if (ref.watch(demoModeProvider)) return DemoAccountRepository();
  return RemoteAccountRepository(
    ref.watch(authRepositoryProvider) as RemoteAuthRepository,
  );
});
