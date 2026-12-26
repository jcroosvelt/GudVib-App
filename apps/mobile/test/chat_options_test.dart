import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';

void main() {
  test('choices kept on the device survive a restart', () {
    final chat = Conversation(
      id: 'c',
      peerId: 'p',
      username: 'u',
      displayName: 'U',
      pinned: true,
      favorite: true,
      theme: 2,
      timer: 86400,
      timerAt: 5,
      messages: [
        ChatMessage(
          id: 'm',
          text: 'salut',
          sentAt: DateTime.now(),
          mine: true,
          replyTo: 'x',
          starred: true,
          pinned: true,
          expiresAt: DateTime.now().add(const Duration(days: 1)),
        ),
      ],
    );
    final back = Conversation.fromJson(chat.toJson());
    expect((back.pinned, back.favorite, back.theme), (true, true, 2));
    expect((back.timer, back.timerAt), (86400, 5));
    final message = back.message('m')!;
    expect(
      (message.replyTo, message.starred, message.pinned),
      ('x', true, true),
    );
    expect(message.expired, isFalse);
  });
}
