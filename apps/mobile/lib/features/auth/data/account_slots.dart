import 'dart:convert';

import 'session_store.dart';

const maxAccounts = 5;

const activeSlotKey = 'gudvib.slot';
const _listKey = 'gudvib.accounts';

/// What a session is made of; each account on this device has its own.
const _sessionKeys = {
  'gudvib.refresh',
  'gudvib.device',
  'gudvib.device_secret',
  'gudvib.profile',
};

/// An account signed in on this device.
class DeviceAccount {
  const DeviceAccount({
    required this.slot,
    required this.username,
    required this.name,
  });

  final int slot;
  final String username;
  final String name;

  Map<String, Object?> toJson() => {
    'slot': slot,
    'username': username,
    'name': name,
  };
}

/// The session of the active account. Slot 0 keeps the plain keys, so the
/// session of an installation from before stays where it is.
class SlotStore implements SessionStore {
  SlotStore(this.inner);

  final SessionStore inner;

  /// Read once: a change of account builds a new repository.
  late final Future<int> _slot = activeSlot(inner);

  Future<String> _name(String key) async {
    final slot = await _slot;
    return slot == 0 || !_sessionKeys.contains(key) ? key : '$key.$slot';
  }

  @override
  Future<String?> read(String key) async => inner.read(await _name(key));

  @override
  Future<void> write(String key, String value) async =>
      inner.write(await _name(key), value);

  @override
  Future<void> delete(String key) async => inner.delete(await _name(key));
}

Future<int> activeSlot(SessionStore store) async =>
    int.tryParse(await store.read(activeSlotKey) ?? '') ?? 0;

Future<void> useSlot(SessionStore store, int slot) =>
    store.write(activeSlotKey, '$slot');

Future<List<DeviceAccount>> deviceAccounts(SessionStore store) async {
  final raw = await store.read(_listKey);
  if (raw == null) return const [];
  return [
    for (final item in jsonDecode(raw) as List)
      if (item case {
        'slot': final int slot,
        'username': final String username,
        'name': final String name,
      })
        DeviceAccount(slot: slot, username: username, name: name),
  ];
}

Future<void> _keep(SessionStore store, List<DeviceAccount> accounts) =>
    store.write(_listKey, jsonEncode([for (final a in accounts) a.toJson()]));

/// Notes that the active slot is signed in as this account.
Future<void> rememberAccount(
  SessionStore store,
  String username,
  String name,
) async {
  final slot = await activeSlot(store);
  await _keep(store, [
    for (final a in await deviceAccounts(store))
      if (a.slot != slot && a.username != username) a,
    DeviceAccount(slot: slot, username: username, name: name),
  ]);
}

/// Drops the active account from the list. Returns one still signed in.
Future<DeviceAccount?> forgetActiveAccount(SessionStore store) async {
  final slot = await activeSlot(store);
  final others = [
    for (final a in await deviceAccounts(store))
      if (a.slot != slot) a,
  ];
  await _keep(store, others);
  return others.firstOrNull;
}

/// The first slot no account uses.
Future<int> freeSlot(SessionStore store) async {
  final used = {for (final a in await deviceAccounts(store)) a.slot};
  return List.generate(
    maxAccounts + 1,
    (i) => i,
  ).firstWhere((slot) => !used.contains(slot));
}
