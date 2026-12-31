import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/auth/data/session_store.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/notifications/data/notice_queue.dart';
import 'package:gudvib/features/notifications/data/phone_notices.dart';
import 'package:gudvib/features/notifications/notices.dart';
import 'package:gudvib/features/settings/preferences.dart';

class _Store implements SessionStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

ChatMessage _theirs(String id, String text, {String from = 'u2'}) =>
    ChatMessage(
      id: id,
      text: text,
      sentAt: DateTime(2026, 12, 30),
      mine: false,
      from: from,
    );

const _data = {
  'kind': 'message',
  'chat': 'c1',
  'body': 'Nouveau message',
  'channel': 'messages_2',
};

void main() {
  Conversation chat({bool locked = false, int unread = 2}) => Conversation(
    id: 'c1',
    displayName: 'Marie',
    locked: locked,
    unread: unread,
    messages: [_theirs('1', 'Salut'), _theirs('2', 'Tu viens ?')],
  );

  test('says who and what, with its two buttons', () {
    final notice = chatNotice(chat(), _data, const Preferences(), 0)!;
    expect(notice.title, 'Marie');
    expect(notice.body, 'Salut\nTu viens ?');
    expect(notice.channel, 'messages_2');
    expect(notice.buttons, NoticeButtons.chat);
  });

  test('gives nothing away of a locked conversation', () {
    final notice = chatNotice(
      chat(locked: true),
      _data,
      const Preferences(),
      0,
    )!;
    expect(notice.title, 'GudVib');
    expect(notice.body, 'Nouveau message');
    expect(notice.buttons, NoticeButtons.none);
  });

  test('says nothing of what was read meanwhile', () {
    expect(chatNotice(chat(unread: 0), _data, const Preferences(), 0), isNull);
  });

  test('a call offers to answer or refuse, and says which call', () {
    final notice = chatNotice(
      chat(),
      {..._data, 'kind': 'call', 'call': 'k1', 'body': 'Appel entrant'},
      const Preferences(),
      0,
    )!;
    expect(notice.buttons, NoticeButtons.call);
    final target = noticeTarget(noticePayload(notice.target))!;
    expect((target.chat, target.call), ('c1', 'k1'));
    // A missed call takes the place of the ringing one.
    final missed = chatNotice(
      chat(),
      {..._data, 'kind': 'missed', 'body': 'Appel manqué'},
      const Preferences(),
      0,
    )!;
    expect(missed.id, notice.id);
  });

  test('finds who is written as @pseudo', () {
    final members = {
      'u1': const GroupMember(
        username: 'jean.paul',
        displayName: 'Jean',
        role: 'member',
      ),
      'u2': const GroupMember(
        username: 'marie',
        displayName: 'Marie',
        role: 'member',
      ),
    };
    expect(mentionedMembers('Merci @Jean.Paul.', members), ['u1']);
    expect(mentionedMembers('marie sans arobase', members), isEmpty);
  });

  test('keeps what waits until it is dealt with', () async {
    final store = _Store();
    await keepNotices(store, [_data]);
    await keepNotices(store, [
      {'act': actionRead, 'chat': 'c1', 'slot': 0},
    ]);
    expect(await takeNotices(store), hasLength(2));
    expect(await takeNotices(store), isEmpty);
  });

  test(
    'the face goes with the name, never for a locked conversation',
    () async {
      final account = _Faces();
      expect(await noticePhoto(account, chat()), [1, 2, 3]);
      expect(await noticePhoto(account, chat()..locked = true), isNull);
    },
  );
}

class _Faces extends Fake implements AccountRepository {
  @override
  Future<Uint8List?> avatar(String username) async =>
      Uint8List.fromList([1, 2, 3]);
}
