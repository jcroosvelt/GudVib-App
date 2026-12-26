/// A message as kept on this device.
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.sentAt,
    required this.mine,
    this.replyTo,
    this.voiceSeconds,
    this.expiresAt,
    this.starred = false,
    this.pinned = false,
  });

  final String id;
  final String text;
  final DateTime sentAt;
  final bool mine;

  /// Id of the message this one answers. Only the id travels: the quoted text
  /// is read from this device, so nobody can put words in another's mouth.
  final String? replyTo;

  /// Length of a voice note. The sound itself is stored apart.
  final int? voiceSeconds;

  /// Set on disappearing messages.
  final DateTime? expiresAt;

  /// Kept on this device only.
  bool starred;
  bool pinned;

  bool get expired => expiresAt?.isBefore(DateTime.now()) ?? false;

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'sentAt': sentAt.toUtc().toIso8601String(),
    'mine': mine,
    'replyTo': ?replyTo,
    'voice': ?voiceSeconds,
    'expiresAt': ?expiresAt?.toUtc().toIso8601String(),
    if (starred) 'starred': true,
    if (pinned) 'pinned': true,
  };

  static ChatMessage fromJson(Map<String, Object?> json) => ChatMessage(
    id: json['id']! as String,
    text: json['text']! as String,
    sentAt: DateTime.parse(json['sentAt']! as String),
    mine: json['mine'] == true,
    replyTo: json['replyTo'] as String?,
    voiceSeconds: json['voice'] as int?,
    expiresAt: DateTime.tryParse('${json['expiresAt']}'),
    starred: json['starred'] == true,
    pinned: json['pinned'] == true,
  );
}

/// A recorded voice note.
class Voice {
  const Voice(this.bytes, this.mime, this.seconds);

  final List<int> bytes;
  final String mime;
  final int seconds;

  /// What lists, quotes and exports show.
  String get label =>
      '🎤 ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// A voice note has no length limit: it travels in as many encrypted parts as
/// it needs. These bounds only protect the receiving device (600 parts are
/// more than a day of speech).
const voicePartBytes = 360000;
const maxVoiceParts = 600;
const voiceTypes = ['audio/webm', 'audio/mp4'];

class Conversation {
  Conversation({
    required this.id,
    required this.peerId,
    required this.username,
    required this.displayName,
    List<ChatMessage>? messages,
    this.unread = 0,
    this.pinned = false,
    this.favorite = false,
    this.locked = false,
    this.theme = 0,
    this.timer = 0,
    this.timerAt = 0,
  }) : messages = messages ?? [];

  final String id;
  final String peerId;
  String username;
  String displayName;

  /// Oldest first.
  final List<ChatMessage> messages;
  int unread;

  /// Choices of this device only.
  bool pinned;
  bool favorite;

  /// Opening it asks for the PIN.
  bool locked;
  int theme;

  /// Seconds before new messages disappear, 0 to keep them. Both sides follow
  /// the latest choice, told apart by [timerAt].
  int timer;
  int timerAt;

  ChatMessage? message(String? id) =>
      messages.where((m) => m.id == id).firstOrNull;

  Map<String, Object?> toJson() => {
    'id': id,
    'peerId': peerId,
    'username': username,
    'displayName': displayName,
    'unread': unread,
    'pinned': pinned,
    'favorite': favorite,
    'locked': locked,
    'theme': theme,
    'timer': timer,
    'timerAt': timerAt,
    'messages': [for (final message in messages) message.toJson()],
  };

  static Conversation fromJson(Map<String, Object?> json) => Conversation(
    id: json['id']! as String,
    peerId: json['peerId']! as String,
    username: json['username']! as String,
    displayName: json['displayName']! as String,
    unread: json['unread'] as int? ?? 0,
    pinned: json['pinned'] == true,
    favorite: json['favorite'] == true,
    locked: json['locked'] == true,
    theme: json['theme'] as int? ?? 0,
    timer: json['timer'] as int? ?? 0,
    timerAt: json['timerAt'] as int? ?? 0,
    messages: [
      for (final message in json['messages']! as List)
        ChatMessage.fromJson(message as Map<String, Object?>),
    ],
  );
}
