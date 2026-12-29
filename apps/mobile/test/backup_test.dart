import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/account/new_device_watch.dart';
import 'package:gudvib/features/auth/data/session_store.dart';
import 'package:gudvib/features/backup/data/backup_crypto.dart';
import 'package:gudvib/features/backup/data/backup_service.dart';
import 'package:gudvib/features/backup/data/drive_backup.dart';
import 'package:gudvib/features/backup/data/history_merge.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Store implements SessionStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Place implements BackupRemote {
  Uint8List? kept;
  var open = true;
  var writes = 0;
  @override
  int get maxBytes => 1 << 20;
  @override
  Future<bool> ready() async => open;
  @override
  Future<void> allow() async {}
  @override
  Future<({Uint8List? payload, DateTime? at})> read() async =>
      (payload: kept, at: kept == null ? null : DateTime.utc(2026, 12, 29));
  @override
  Future<void> write(Uint8List payload) async {
    writes++;
    kept = payload;
  }

  @override
  Future<void> remove() async => kept = null;
}

class _Messaging implements Messaging {
  @override
  String get userId => 'me';
  @override
  Future<List<Map<String, Object?>>> exportHistory() async => historyForBackup([
    Conversation(id: 'c', messages: [_message('1', 0)]),
  ]);
  @override
  Future<int> importHistory(List<Object?> history) async => history.length;
  @override
  Object? noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Access implements DriveAccess {
  var _n = 0;
  @override
  Future<String?> token({bool ask = false}) async => 't$_n';
  @override
  Future<void> forget(String token) async => _n++;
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

  test('the copy moves to Google Drive under the same key', () async {
    final server = _Place(), drive = _Place();
    final store = _Store();
    final backups = Backups(
      remotes: {BackupPlace.server: server, BackupPlace.drive: drive},
      store: store,
      messaging: _Messaging(),
    );
    final key = await backups.enable();
    expect(server.kept, isNotNull);
    await backups.choose(BackupPlace.drive);
    expect(drive.kept, isNotNull);
    expect(server.kept, isNull);
    expect(await backups.restore(key), 1);
    expect((await backups.status()).place, BackupPlace.drive);
    // Access withdrawn: nothing is asked and nothing fails by itself.
    drive.open = false;
    expect((await backups.status()).needsAccess, isTrue);
    store.values.removeWhere((k, _) => k.contains('.last.'));
    await backups.backupIfDue();
    expect(drive.writes, 1);
  });

  test('Google Drive: one file in the folder of GudVib', () async {
    final asked = <String>[];
    var refused = true;
    Uint8List? stored;
    final drive = DriveBackupRemote(
      _Access(),
      'me',
      client: MockClient((request) async {
        asked.add('${request.method} ${request.url.path}');
        // A token Google no longer takes is replaced once.
        if (refused) {
          refused = false;
          return http.Response('', 401);
        }
        final query = request.url.queryParameters;
        if (query['spaces'] == 'appDataFolder') {
          return http.Response(
            jsonEncode({
              'files': [
                if (stored != null)
                  {'id': 'f1', 'modifiedTime': '2026-12-29T10:00:00Z'},
              ],
            }),
            200,
          );
        }
        if (query['uploadType'] == 'resumable') {
          if (request.method == 'POST') {
            expect(jsonDecode(request.body), {
              'name': 'gudvib-sauvegarde-me.bin',
              'parents': ['appDataFolder'],
            });
          }
          return http.Response(
            '',
            200,
            headers: {'location': 'https://www.googleapis.com/upload/session'},
          );
        }
        if (request.method == 'PUT') stored = request.bodyBytes;
        if (request.method == 'DELETE') stored = null;
        return http.Response.bytes(
          request.method == 'GET' ? stored! : const [],
          200,
        );
      }),
    );
    expect((await drive.read()).payload, isNull);
    await drive.write(Uint8List.fromList([1, 2, 3]));
    expect((await drive.read()).payload, [1, 2, 3]);
    await drive.write(Uint8List.fromList([4]));
    expect(asked, contains('PATCH /upload/drive/v3/files/f1'));
    await drive.remove();
    expect(stored, isNull);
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
