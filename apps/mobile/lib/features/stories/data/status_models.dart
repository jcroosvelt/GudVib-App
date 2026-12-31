import '../../browser/link_preview.dart';
import '../../media/data/media_models.dart';

/// A status: it travels end to end encrypted like a message and leaves every
/// device after [statusLife].
class StatusPost {
  StatusPost({
    required this.id,
    required this.author,
    required this.at,
    this.group,
    this.text = '',
    this.background = 0,
    this.font = 0,
    this.effect = 'none',
    this.motion = 'none',
    this.voiceSeconds,
    this.media,
    this.preview,
    this.downloadable = false,
    this.noCapture = false,
    this.days = 1,
    this.mine = false,
    this.seen = false,
    this.liked = false,
    this.waiting = false,
    this.toUpload = false,
    List<String>? pending,
    List<String>? targets,
    Map<String, bool>? viewers,
    Set<String>? sharedBy,
  }) : pending = pending ?? [],
       targets = targets ?? [],
       viewers = viewers ?? {},
       sharedBy = sharedBy ?? {};

  final String id;

  /// Account that published it, as the encryption says.
  final String author;
  DateTime at;

  /// Of mine: written here and not yet gone to everyone.
  bool waiting;

  /// Of mine: its file is still to be sent to the server.
  bool toUpload;

  /// Of mine: the conversations it has still to go to.
  final List<String> pending;

  /// The group it was published in; null for a status to contacts.
  final String? group;

  final String text;

  /// Index among the colours, then the gradients.
  final int background;
  final int font;
  final String effect;
  final String motion;

  /// Set on a voice status.
  final int? voiceSeconds;

  /// What the first link of a text status leads to.
  final LinkPreview? preview;

  /// Photo or video; [text] is then its caption.
  MediaRef? media;

  /// The author asks that it not be captured on screen.
  final bool noCapture;

  /// The author lets others save the file.
  final bool downloadable;

  /// How long it stays: one day, up to seven with Premium.
  final int days;

  final bool mine;
  bool seen;
  bool liked;

  /// Of mine: the conversations it went to.
  final List<String> targets;

  /// Of mine: who saw it, and whether they liked it.
  final Map<String, bool> viewers;

  /// Of mine: who shared it again.
  final Set<String> sharedBy;

  /// Its time starts when it leaves: one that waits does not run out.
  bool get expired =>
      !waiting && DateTime.now().difference(at) >= statusLife * days;

  /// What quotes and lists show.
  String get excerpt {
    if (voiceSeconds != null) return '🎤';
    final line = text.replaceAll('\n', ' ');
    final file = media;
    if (file != null) return '${file.label} ${line.characters60}'.trim();
    return line.characters60;
  }

  /// What travels. Nothing about views or targets leaves this device.
  Map<String, Object?> toContent() => {
    'v': 1,
    'type': 'status',
    'id': id,
    'at': at.toUtc().toIso8601String(),
    'text': text,
    'background': background,
    'font': font,
    'effect': effect,
    'motion': motion,
    'media': ?media?.toJson(),
    'preview': ?preview?.toJson(),
    if (downloadable) 'download': true,
    if (noCapture) 'noCapture': true,
    if (days > 1) 'days': days,
  };

  Map<String, Object?> toJson() => {
    ...toContent(),
    'author': author,
    'group': ?group,
    'voice': ?voiceSeconds,
    'mine': mine,
    'seen': seen,
    'liked': liked,
    'targets': targets,
    if (waiting) 'waiting': true,
    if (toUpload) 'toUpload': true,
    if (pending.isNotEmpty) 'pending': pending,
    'viewers': viewers,
    'sharedBy': sharedBy.toList(),
  };

  static StatusPost fromJson(Map<String, Object?> json) => StatusPost(
    id: json['id']! as String,
    author: json['author']! as String,
    at: DateTime.parse(json['at']! as String).toLocal(),
    group: json['group'] as String?,
    text: json['text'] as String? ?? '',
    background: json['background'] as int? ?? 0,
    font: json['font'] as int? ?? 0,
    effect: json['effect'] as String? ?? 'none',
    motion: json['motion'] as String? ?? 'none',
    voiceSeconds: json['voice'] as int?,
    media: MediaRef.fromJson(json['media']),
    preview: LinkPreview.fromJson(json['preview']),
    downloadable: json['download'] == true,
    noCapture: json['noCapture'] == true,
    days: statusDays(json['days']),
    mine: json['mine'] == true,
    seen: json['seen'] == true,
    liked: json['liked'] == true,
    targets: (json['targets'] as List?)?.cast<String>().toList(),
    waiting: json['waiting'] == true,
    toUpload: json['toUpload'] == true,
    pending: (json['pending'] as List?)?.cast<String>().toList(),
    viewers: (json['viewers'] as Map?)?.cast<String, bool>(),
    sharedBy: (json['sharedBy'] as List?)?.cast<String>().toSet(),
  );
}

const statusLife = Duration(hours: 24);

const maxStatusDays = 7;

/// What travels, held within what Premium allows.
int statusDays(Object? value) =>
    value is int ? value.clamp(1, maxStatusDays) : 1;

/// Longest voice status, in seconds: it travels in one encrypted part.
const maxStatusVoiceSeconds = 60;

/// Longer texts are refused: the editor stops at 200.
const maxStatusText = 500;

extension on String {
  String get characters60 =>
      runes.length <= 60 ? this : '${String.fromCharCodes(runes.take(60))}…';
}
