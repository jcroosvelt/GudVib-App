// A message is kept in universal time and shown in the time of the phone.
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';

void main() {
  test('a message read back is in the time of the phone', () {
    final written = DateTime(2026, 12, 29, 17, 9);
    final kept = ChatMessage(
      id: 'a',
      text: 'Hello',
      sentAt: written,
      mine: true,
    ).toJson();
    expect(kept['sentAt'], endsWith('Z'));
    final read = ChatMessage.fromJson(kept);
    expect(read.sentAt.isUtc, isFalse);
    expect(read.sentAt, written);
  });
}
