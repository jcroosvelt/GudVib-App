/// A message as kept on this device.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.sentAt,
    required this.mine,
  });

  final String id;
  final String text;
  final DateTime sentAt;
  final bool mine;

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'sentAt': sentAt.toUtc().toIso8601String(),
    'mine': mine,
  };

  static ChatMessage fromJson(Map<String, Object?> json) => ChatMessage(
    id: json['id']! as String,
    text: json['text']! as String,
    sentAt: DateTime.parse(json['sentAt']! as String),
    mine: json['mine'] == true,
  );
}

class Conversation {
  Conversation({
    required this.id,
    required this.peerId,
    required this.username,
    required this.displayName,
    List<ChatMessage>? messages,
    this.unread = 0,
  }) : messages = messages ?? [];

  final String id;
  final String peerId;
  String username;
  String displayName;

  /// Oldest first.
  final List<ChatMessage> messages;
  int unread;

  Map<String, Object?> toJson() => {
    'id': id,
    'peerId': peerId,
    'username': username,
    'displayName': displayName,
    'unread': unread,
    'messages': [for (final message in messages) message.toJson()],
  };

  static Conversation fromJson(Map<String, Object?> json) => Conversation(
    id: json['id']! as String,
    peerId: json['peerId']! as String,
    username: json['username']! as String,
    displayName: json['displayName']! as String,
    unread: json['unread'] as int? ?? 0,
    messages: [
      for (final message in json['messages']! as List)
        ChatMessage.fromJson(message as Map<String, Object?>),
    ],
  );
}
