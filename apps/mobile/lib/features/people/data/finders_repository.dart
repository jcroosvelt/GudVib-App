// Finding people without searching: the phone book and who is close.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../account/account_repository.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/remote_auth_repository.dart';
import 'device_people.dart';

class Suggestions {
  const Suggestions({
    this.enabled = false,
    this.hasNumber = false,
    this.items = const [],
  });

  /// This account gave its phone book.
  final bool enabled;

  /// Without a number of its own, nobody who has it can be suggested.
  final bool hasNumber;
  final List<Contact> items;
}

class Nearby {
  const Nearby(this.username, this.displayName, this.km, this.link);

  final String username;
  final String displayName;

  /// Less than this many kilometres away: 1 or 5.
  final int km;

  /// `none`, `sent`, `received` or `accepted`.
  final String link;

  static Nearby? fromJson(Object? json) {
    if (json case {
      'username': final String u,
      'displayName': final String n,
      'km': final int km,
      'link': final String link,
    }) {
      return Nearby(u, n, km, link);
    }
    return null;
  }
}

/// Calls throw [AuthFailure].
abstract interface class FindersRepository {
  Future<void> savePhonebook(List<String> numbers);

  Future<void> forgetPhonebook();

  Future<Suggestions> suggestions();

  /// Also makes this account visible to those close by, until [leaveNearby].
  Future<List<Nearby>> nearby(Place place);

  Future<void> leaveNearby();
}

class RemoteFinders implements FindersRepository {
  RemoteFinders(this._session);

  final RemoteAuthRepository _session;

  @override
  Future<void> savePhonebook(List<String> numbers) => _session.authorised(
    (token) => _session.client.putJson(
      'me/phonebook',
      token: token,
      body: {'numbers': numbers},
    ),
  );

  @override
  Future<void> forgetPhonebook() => _session.authorised(
    (token) => _session.client.deleteJson('me/phonebook', token: token),
  );

  @override
  Future<Suggestions> suggestions() async {
    final body = await _session.authorised(
      (token) => _session.client.getJson('me/suggestions', token: token),
    );
    return Suggestions(
      enabled: body['enabled'] == true,
      hasNumber: body['hasNumber'] == true,
      items: [
        for (final item in body['items'] is List ? body['items']! as List : [])
          ?Contact.fromJson(item),
      ],
    );
  }

  @override
  Future<List<Nearby>> nearby(Place place) async {
    final body = await _session.authorised(
      (token) => _session.client.putJson(
        'me/nearby',
        token: token,
        body: {
          'latitude': place.latitude,
          'longitude': place.longitude,
          'stay': true,
        },
      ),
    );
    return [
      for (final item in body['items'] is List ? body['items']! as List : [])
        ?Nearby.fromJson(item),
    ];
  }

  @override
  Future<void> leaveNearby() => _session.authorised(
    (token) => _session.client.deleteJson('me/nearby', token: token),
  );
}

/// The demonstration mode: invented people, nothing leaves the phone.
class DemoFinders implements FindersRepository {
  var _enabled = false;

  @override
  Future<void> savePhonebook(List<String> numbers) async => _enabled = true;

  @override
  Future<void> forgetPhonebook() async => _enabled = false;

  @override
  Future<Suggestions> suggestions() async => Suggestions(
    enabled: _enabled,
    hasNumber: true,
    items: [
      if (_enabled)
        for (final c in Demo.contacts.skip(3)) Contact(c.username, c.name),
    ],
  );

  @override
  Future<List<Nearby>> nearby(Place place) async => [
    for (final (i, c) in Demo.contacts.take(3).indexed)
      Nearby(c.username, c.name, i < 2 ? 1 : 5, i == 0 ? 'accepted' : 'none'),
  ];

  @override
  Future<void> leaveNearby() async {}
}

final findersProvider = Provider<FindersRepository>((ref) {
  if (ref.watch(demoModeProvider)) return DemoFinders();
  return RemoteFinders(
    ref.watch(authRepositoryProvider) as RemoteAuthRepository,
  );
});

/// What this account chose about being found nearby: nothing yet, [nearbyVisible]
/// or [nearbyHidden].
String nearbyVisibleKey(String userId) => 'gudvib.nearby.visible.$userId';
const nearbyVisible = '1';
const nearbyHidden = '0';
