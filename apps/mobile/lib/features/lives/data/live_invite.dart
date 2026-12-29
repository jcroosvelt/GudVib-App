/// What a connection receives, end to end encrypted, when someone goes live:
/// the key of the sound and picture, and the title. The server has neither.
class LiveInvite {
  const LiveInvite({
    required this.id,
    required this.chatId,
    required this.author,
    required this.key,
    required this.video,
    required this.at,
    this.title = '',
    this.noCapture = false,
  });

  /// The server ends a broadcast after this long.
  static const life = Duration(hours: 6);

  static const maxTitle = 80;

  factory LiveInvite.fromJson(Map<String, Object?> json) => LiveInvite(
    id: json['id']! as String,
    chatId: json['chatId']! as String,
    author: json['author']! as String,
    key: json['key']! as String,
    video: json['video']! as bool,
    at: DateTime.fromMillisecondsSinceEpoch(json['at']! as int),
    title: json['title'] as String? ?? '',
    noCapture: json['noCapture'] == true,
  );

  final String id;

  /// The direct conversation with whoever broadcasts.
  final String chatId;

  /// Account that broadcasts, as the encryption says.
  final String author;
  final String key;
  final bool video;
  final DateTime at;
  final String title;

  /// The author asks that it not be captured on screen.
  final bool noCapture;

  bool get expired => DateTime.now().difference(at) >= life;

  Map<String, Object?> toJson() => {
    'id': id,
    'chatId': chatId,
    'author': author,
    'key': key,
    'video': video,
    'at': at.millisecondsSinceEpoch,
    'title': title,
    'noCapture': noCapture,
  };
}
