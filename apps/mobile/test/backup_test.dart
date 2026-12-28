import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/account/new_device_watch.dart';
import 'package:gudvib/features/auth/data/session_store.dart';
import 'package:gudvib/features/backup/data/backup_crypto.dart';
import 'package:gudvib/features/backup/data/history_merge.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';

class _Store implements SessionStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

ChatMessage _message(
  String id,
  int minute, {
  bool deleted = false,
  DateTime? expiresAt,
}) => ChatMessage(
  id: id,
  text: deleted ? '' : 'secret $id',
  sentAt: DateTime.utc(2026, 12, 1, 10, minute),
  mine: false,
  deleted: deleted,
  expiresAt: expiresAt,
);

void main() {
  test('a written key is read back, however it is typed', () {
    final key = newBackupKey();
    final text = formatBackupKey(key);
    expect(text.replaceAll(' ', '').length, 52);
    expect(parseBackupKey(text), key);
    expect(parseBackupKey(text.toLowerCase().replaceAll(' ', '-')), key);
    expect(parseBackupKey(text.substring(2)), isNull);
    expect(parseBackupKey('U' * 52), isNull);
  });

  test('only the right key and account open a copy', () async {
    final chat = Conversation(id: 'c', messages: [_message('1', 0)]);
    final key = newBackupKey();
    final sealed = await sealBackup(historyForBackup([chat]), key, 'me');
    expect(String.fromCharCodes(sealed), isNot(contains('secret')));
    expect(await openBackup(sealed, key, 'me'), hasLength(1));
    expect(await openBackup(sealed, newBackupKey(), 'me'), isNull);
    expect(await openBackup(sealed, key, 'someone else'), isNull);
    final altered = Uint8List.fromList(sealed)..[sealed.length ~/ 2] ^= 1;
    expect(await openBackup(altered, key, 'me'), isNull);
    expect(await openBackup(Uint8List(3), key, 'me'), isNull);
  });

  test('restoring adds what is missing and undoes nothing', () {
    final old = Conversation(
      id: 'c',
      messages: [
        _message('1', 0),
        _message('2', 1),
        _message('3', 2),
        _message('gone', 3, expiresAt: DateTime.utc(2100)),
      ],
    )..pinned = true;
    final history = historyForBackup([old, Conversation(id: 'other')]);
    final local = {
      'c': Conversation(
        id: 'c',
        messages: [_message('2', 1, deleted: true), _message('4', 4)],
      ),
    };
    expect(mergeHistory(local, history), 2);
    final chat = local['c']!;
    expect(chat.messages.map((m) => m.id), ['1', '2', '3', '4']);
    expect(chat.message('2')!.deleted, isTrue);
    expect(chat.pinned, isTrue);
    expect(local, contains('other'));
    expect(mergeHistory(local, history), 0);
  });

  test('a device is announced once, after it appears', () async {
    final store = _Store();
    const mine = Device(id: 'a', platform: 'android', current: true);
    const older = Device(id: 'b', platform: 'web', current: false);
    const newer = Device(id: 'c', platform: 'ios', current: false);
    expect(await unknownDevices([mine, older], store), isEmpty);
    final found = await unknownDevices([mine, older, newer], store);
    expect(found.single.id, 'c');
    await acknowledgeDevice([mine, older, newer], 'c', store);
    expect(await unknownDevices([mine, older, newer], store), isEmpty);
  });
}
