import 'dart:convert';
import 'dart:typed_data';

import '../../browser/link_preview.dart';
import '../../media/data/media_models.dart';
import '../../people/data/device_people.dart';
import 'capsule.dart';
import 'living_card.dart';

/// What lists, quotes and exports show for a shared position.
const placeLabel = '📍 Position';

/// A message as kept on this device.
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.sentAt,
    required this.mine,
    this.replyTo,
    this.statusQuote,
    this.voiceSeconds,
    this.voiceFile,
    this.media,
    this.place,
    this.card,
    this.capsule,
    this.toFetch = false,
    this.waiting = false,
    this.toUpload = false,
    this.failed = false,
    this.aboutId,
    this.call,
    this.preview,
    this.expiresAt,
    this.starred = false,
    this.pinned = false,
    this.status = 0,
    this.myReaction,
    Map<String, String>? otherReactions,
    this.edited = false,
    this.forwarded = false,
    this.deleted = false,
    this.from,
    Set<String>? deliveredTo,
    Set<String>? readBy,
  }) : otherReactions = otherReactions ?? {},
       deliveredTo = deliveredTo ?? {},
       readBy = readBy ?? {};

  /// Members of a group who said they got, or read, a message of mine.
  final Set<String> deliveredTo;
  final Set<String> readBy;

  /// Account that wrote it, as the encrypted group says.
  final String? from;

  final String id;
  String text;
  final DateTime sentAt;
  final bool mine;

  /// Id of the message this one answers. Only the id travels: the quoted text
  /// is read from this device, so nobody can put words in another's mouth.
  final String? replyTo;

  /// Start of the status this message answers, as this device knows it.
  final String? statusQuote;

  /// Length of a voice note. The sound itself is stored apart.
  int? voiceSeconds;

  /// The sound of a voice note received and not yet on this device.
  MediaRef? voiceFile;

  /// Photo or video, gone once deleted for everyone.
  MediaRef? media;

  /// A position shared once, gone once deleted for everyone.
  Place? place;

  /// A poll or a list of tasks, with what each one did to it.
  LivingCard? card;

  /// Words and files sealed until a date.
  Capsule? capsule;

  /// Its file is still to be brought to this device.
  bool toFetch;

  /// Written without a network: it leaves when the network is back.
  bool waiting;

  /// Its file is only on this device so far.
  bool toUpload;

  /// It waited and can no longer be sent.
  bool failed;

  /// The status a waiting message answers.
  final String? aboutId;

  /// What the first link leads to, as its sender saw it.
  LinkPreview? preview;

  /// 'audio' or 'video' for the trace of a call.
  final String? call;

  /// For my messages: [sent], [delivered] or [read].
  int status;
  static const sent = 0;
  static const delivered = 1;
  static const read = 2;

  String? myReaction;

  /// Reactions of the others, by account.
  final Map<String, String> otherReactions;
  String? get theirReaction => otherReactions.values.firstOrNull;
  bool edited;

  /// It was written elsewhere and passed on here.
  final bool forwarded;

  /// Deleted for everyone: only the trace remains.
  bool deleted;

  /// Each emoji once, with its count when several chose it.
  String get reactions {
    final counts = <String, int>{};
    for (final emoji in [?myReaction, ...otherReactions.values]) {
      counts[emoji] = (counts[emoji] ?? 0) + 1;
    }
    return [
      for (final MapEntry(:key, :value) in counts.entries)
        value > 1 ? '$key $value' : key,
    ].join(' ');
  }

  /// Time left to correct or to take back a message of mine.
  bool get canEdit =>
      mine &&
      !deleted &&
      voiceSeconds == null &&
      media == null &&
      place == null &&
      card == null &&
      capsule == null &&
      call == null &&
      DateTime.now().difference(sentAt) < const Duration(minutes: 15);
  bool get canDeleteForAll =>
      mine &&
      !deleted &&
      DateTime.now().difference(sentAt) < const Duration(hours: 48);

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
    'statusQuote': ?statusQuote,
    'voice': ?voiceSeconds,
    'voiceFile': ?voiceFile?.toJson(),
    'media': ?media?.toJson(),
    'place': ?place?.toJson(),
    'card': ?card?.toJson(),
    'capsule': ?capsule?.toJson(),
    if (toFetch) 'fetch': true,
    if (waiting) 'waiting': true,
    if (toUpload) 'upload': true,
    if (failed) 'failed': true,
    'about': ?aboutId,
    'call': ?call,
    'preview': ?preview?.toJson(),
    'expiresAt': ?expiresAt?.toUtc().toIso8601String(),
    if (starred) 'starred': true,
    if (pinned) 'pinned': true,
    if (status != sent) 'status': status,
    'myReaction': ?myReaction,
    if (otherReactions.isNotEmpty) 'reactions': otherReactions,
    'from': ?from,
    if (deliveredTo.isNotEmpty) 'deliveredTo': deliveredTo.toList(),
    if (readBy.isNotEmpty) 'readBy': readBy.toList(),
    if (edited) 'edited': true,
    if (forwarded) 'forwarded': true,
    if (deleted) 'deleted': true,
  };

  static ChatMessage fromJson(Map<String, Object?> json) => ChatMessage(
    id: json['id']! as String,
    text: json['text']! as String,
    // Kept in universal time, shown in the time of the phone.
    sentAt: DateTime.parse(json['sentAt']! as String).toLocal(),
    mine: json['mine'] == true,
    replyTo: json['replyTo'] as String?,
    statusQuote: json['statusQuote'] as String?,
    voiceSeconds: json['voice'] as int?,
    voiceFile: MediaRef.fromJson(json['voiceFile']),
    media: MediaRef.fromJson(json['media']),
    place: Place.fromJson(json['place']),
    card: LivingCard.fromJson(json['card']),
    capsule: Capsule.fromJson(json['capsule']),
    toFetch: json['fetch'] == true,
    waiting: json['waiting'] == true,
    toUpload: json['upload'] == true,
    failed: json['failed'] == true,
    aboutId: json['about'] as String?,
    call: json['call'] as String?,
    preview: LinkPreview.fromJson(json['preview']),
    expiresAt: DateTime.tryParse('${json['expiresAt']}')?.toLocal(),
    starred: json['starred'] == true,
    pinned: json['pinned'] == true,
    status: json['status'] as int? ?? sent,
    myReaction: json['myReaction'] as String?,
    otherReactions: (json['reactions'] as Map?)?.cast<String, String>(),
    from: json['from'] as String?,
    deliveredTo: (json['deliveredTo'] as List?)?.cast<String>().toSet(),
    readBy: (json['readBy'] as List?)?.cast<String>().toSet(),
    edited: json['edited'] == true,
    forwarded: json['forwarded'] == true,
    deleted: json['deleted'] == true,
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

/// An invitation to a group. Its name is only known once inside.
class Invitation {
  const Invitation({
    required this.id,
    required this.from,
    required this.handle,
  });

  final String id;
  final String from;
  final String handle;
}

/// Someone in a group, as the server lists them.
class GroupMember {
  const GroupMember({
    required this.username,
    required String displayName,
    required this.role,
    this.nameColor = 0,
  }) : realName = displayName;

  final String username;

  /// The name they give themselves, as the server says it.
  final String realName;

  /// In a group, people are known by their handle alone. An owner who stays
  /// anonymous has none: "Admin".
  String get displayName => username.isEmpty ? realName : '@$username';

  /// The colour they chose for their name.
  final int nameColor;

  /// `owner`, `admin` or `member`.
  final String role;

  bool get admin => role != 'member';

  Map<String, Object?> toJson() => {
    'username': username,
    'displayName': realName,
    'role': role,
    'nameColor': nameColor,
  };

  static GroupMember fromJson(Map<String, Object?> json) => GroupMember(
    username: json['username']! as String,
    displayName: json['displayName']! as String,
    role: json['role']! as String,
    nameColor: json['nameColor'] as int? ?? 0,
  );
}

class Conversation {
  Conversation({
    required this.id,
    this.peerId = '',
    this.username = '',
    String displayName = '',
    this.alias = '',
    this.isGroup = false,
    this.name = '',
    this.nameAt = 0,
    Map<String, GroupMember>? members,
    this.left = false,
    Map<String, String>? formerNames,
    List<String>? invited,
    this.membersCanSend = true,
    this.membersCanAdd = false,
    this.description = '',
    this.photo = '',
    this.contact = false,
    List<ChatMessage>? messages,
    this.unread = 0,
    this.pinned = false,
    this.archived = false,
    this.favorite = false,
    this.locked = false,
    this.theme = 0,
    this.noCapture = false,
    this.timer = 0,
    this.timerAt = 0,
  }) : realName = displayName,
       messages = messages ?? [],
       members = members ?? {},
       invited = invited ?? [],
       formerNames = formerNames ?? {};

  /// The other side asks that this conversation not be captured.
  bool noCapture;

  final String id;
  final String peerId;
  String username;

  /// The name this account gives itself, as the server says it.
  String realName;

  /// The name I give this contact, on this device. Empty for their own.
  String alias;

  /// What is shown.
  String get displayName => alias.isEmpty ? realName : alias;
  set displayName(String value) => realName = value;

  final bool isGroup;

  /// Name of a group. It travels encrypted: empty until it has arrived.
  String name;
  int nameAt;

  /// Members of a group, by account.
  Map<String, GroupMember> members;

  /// No longer a member of the group: nothing more can be sent or received.
  bool left;

  /// Names of those who are gone: what they wrote stays signed.
  final Map<String, String> formerNames;

  /// The owner of this group is shown to the others as "Admin".
  var ownerAnonymous = false;

  /// Usernames invited to the group who have not answered.
  List<String> invited;

  /// What plain members of a group may do. Administrators always may.
  bool membersCanSend;
  bool membersCanAdd;

  /// What a group is for. It travels encrypted, like the name.
  String description;

  /// Small picture of a group, base64. It travels encrypted, like the name.
  String photo;

  bool _admin(String? userId) => members[userId]?.admin ?? false;

  /// Whether this member is the owner shown to us as "Admin" alone.
  bool hides(String? userId) => members[userId]?.username.isEmpty ?? false;
  bool maySend(String? userId) => !isGroup || membersCanSend || _admin(userId);
  bool mayAdd(String? userId) => membersCanAdd || _admin(userId);

  /// The picture, the name and the description: administrators only.
  bool mayEdit(String? userId) => _admin(userId);

  /// I have written to this person: they may see my statuses.
  bool contact;
  bool get isContact => !isGroup && (contact || messages.any((m) => m.mine));

  Uint8List? _bytes;
  String _decoded = '';

  /// The picture, decoded once.
  Uint8List? get photoBytes {
    if (photo != _decoded) {
      _decoded = photo;
      try {
        _bytes = photo.isEmpty ? null : base64.decode(photo);
      } on FormatException {
        _bytes = null;
      }
    }
    return _bytes;
  }

  /// What lists and headers show for a group.
  void nameFromMembers() {
    if (!isGroup) return;
    displayName = name.isNotEmpty
        ? name
        : members.values.map((m) => m.displayName).join(', ');
  }

  int colourOf(ChatMessage message) => members[message.from]?.nameColor ?? 0;

  /// Who wrote [message], when it has to be said.
  String authorOf(ChatMessage message) =>
      members[message.from]?.displayName ??
      formerNames[message.from] ??
      displayName;

  /// Oldest first.
  final List<ChatMessage> messages;
  int unread;

  /// Choices of this device only.
  bool pinned;
  bool favorite;

  /// Put aside from the list, without losing anything.
  bool archived;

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
    'displayName': realName,
    if (alias.isNotEmpty) 'alias': alias,
    if (isGroup) ...{
      'group': true,
      'name': name,
      'nameAt': nameAt,
      'members': {
        for (final MapEntry(:key, :value) in members.entries)
          key: value.toJson(),
      },
      if (left) 'left': true,
      if (formerNames.isNotEmpty) 'formerNames': formerNames,
      if (invited.isNotEmpty) 'invited': invited,
      'membersCanSend': membersCanSend,
      'membersCanAdd': membersCanAdd,
      if (ownerAnonymous) 'ownerAnonymous': true,
      if (description.isNotEmpty) 'description': description,
      if (photo.isNotEmpty) 'photo': photo,
    },
    if (contact) 'contact': true,
    'unread': unread,
    'pinned': pinned,
    if (archived) 'archived': true,
    'favorite': favorite,
    'locked': locked,
    if (noCapture) 'noCapture': true,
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
    alias: json['alias'] as String? ?? '',
    isGroup: json['group'] == true,
    name: json['name'] as String? ?? '',
    nameAt: json['nameAt'] as int? ?? 0,
    members: {
      for (final MapEntry(:key, :value)
          in ((json['members'] as Map?) ?? const {}).entries)
        key as String: GroupMember.fromJson(value as Map<String, Object?>),
    },
    left: json['left'] == true,
    formerNames: (json['formerNames'] as Map?)?.cast<String, String>(),
    invited: (json['invited'] as List?)?.cast<String>().toList(),
    membersCanSend: json['membersCanSend'] != false,
    membersCanAdd: json['membersCanAdd'] == true,
    description: json['description'] as String? ?? '',
    photo: json['photo'] as String? ?? '',
    contact: json['contact'] == true,
    unread: json['unread'] as int? ?? 0,
    pinned: json['pinned'] == true,
    archived: json['archived'] == true,
    favorite: json['favorite'] == true,
    locked: json['locked'] == true,
    theme: json['theme'] as int? ?? 0,
    noCapture: json['noCapture'] == true,
    timer: json['timer'] as int? ?? 0,
    timerAt: json['timerAt'] as int? ?? 0,
    messages: [
      for (final message in json['messages']! as List)
        ChatMessage.fromJson(message as Map<String, Object?>),
    ],
  )..ownerAnonymous = json['ownerAnonymous'] == true;
}
