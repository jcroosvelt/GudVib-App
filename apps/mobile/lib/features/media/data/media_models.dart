import 'dart:convert';
import 'dart:typed_data';

/// Files up to this size come in by themselves; larger ones wait to be opened.

/// Largest file without Premium, and longest video in a status.
const freeMediaBytes = 100 * 1024 * 1024;
const premiumMediaBytes = 250 * 1024 * 1024;

/// Largest file this account may send; the server checks it again.
int maxMediaBytes = freeMediaBytes;
const maxStatusVideoSeconds = 5 * 60;

const photoTypes = ['image/jpeg'];
const videoTypes = ['video/mp4', 'video/webm', 'video/quicktime'];

final _mime = RegExp(r'^[a-z]+/[A-Za-z0-9.+-]{1,100}$');

/// A name from someone else never chooses where the file goes.
String safeFileName(String name) {
  final clean = name
      .split(RegExp(r'[/\\]'))
      .last
      .replaceAll(RegExp(r'[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]'), '')
      .replaceAll(RegExp(r'^\.+'), '')
      .trim();
  if (clean.isEmpty) return 'fichier';
  return clean.length <= 200 ? clean : clean.substring(clean.length - 200);
}

const _byExtension = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'ogg': 'audio/ogg',
  'pdf': 'application/pdf',
  'txt': 'text/plain',
  'csv': 'text/csv',
  'zip': 'application/zip',
  'doc': 'application/msword',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'apk': 'application/vnd.android.package-archive',
};

String mimeOfName(String name) =>
    _byExtension[name.split('.').last.toLowerCase()] ??
    'application/octet-stream';

String fileSize(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).ceil()} Ko'
    : '${(bytes / 1024 / 1024).toStringAsFixed(1)} Mo';

/// A photo or a video ready to send.
class MediaDraft {
  const MediaDraft({
    required this.bytes,
    required this.mime,
    required this.width,
    required this.height,
    this.seconds,
    this.thumb,
    this.name,
    this.source,
    this.album,
  });

  /// Shared by the photos and videos sent together.
  final String? album;

  MediaDraft inAlbum(String id) => MediaDraft(
    bytes: bytes,
    mime: mime,
    width: width,
    height: height,
    seconds: seconds,
    thumb: thumb,
    name: name,
    source: source,
    album: id,
  );

  /// The photo as it was picked, to apply effects or send it in HD. It never
  /// leaves the device.
  final Uint8List? source;

  /// A file sent as it is, whatever it holds: nothing is changed in it.
  factory MediaDraft.file(Uint8List bytes, String name) => MediaDraft(
    bytes: bytes,
    mime: mimeOfName(name),
    width: 0,
    height: 0,
    name: safeFileName(name),
  );

  /// Set for a file sent as a file.
  final String? name;

  final Uint8List bytes;
  final String mime;
  final int width;
  final int height;

  /// Set for videos only.
  final int? seconds;

  /// Small preview of a photo, carried inside the encrypted message.
  final Uint8List? thumb;

  bool get video => seconds != null;
}

/// What an encrypted message says about a file: where it is and how to read it.
/// The key never goes to the server.
class MediaRef {
  const MediaRef({
    required this.id,
    required this.key,
    required this.mime,
    required this.size,
    required this.width,
    required this.height,
    this.seconds,
    this.thumb,
    this.name,
    this.album,
  });

  /// Shared by the photos and videos sent together, shown as one.
  final String? album;

  final String? name;
  bool get file => name != null;

  final String id;
  final String key;
  final String mime;
  final int size;
  final int width;
  final int height;
  final int? seconds;
  final String? thumb;

  bool get video => seconds != null;

  /// The same file under the id the server gave it.
  MediaRef withId(String id) => MediaRef(
    id: id,
    key: key,
    mime: mime,
    size: size,
    width: width,
    height: height,
    seconds: seconds,
    thumb: thumb,
    name: name,
    album: album,
  );

  /// What lists, quotes and exports show.
  String get label {
    if (name != null) return '📄 $name';
    final time = seconds;
    return time == null
        ? '📷 Photo'
        : '🎬 ${time ~/ 60}:${(time % 60).toString().padLeft(2, '0')}';
  }

  Uint8List? get thumbBytes => thumb == null ? null : base64.decode(thumb!);

  Map<String, Object?> toJson() => {
    'id': id,
    'key': key,
    'mime': mime,
    'size': size,
    'width': width,
    'height': height,
    'seconds': ?seconds,
    'thumb': ?thumb,
    'name': ?name,
    'album': ?album,
  };

  /// Null for anything that does not hold together: it came from someone else.
  static MediaRef? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final key = json['key'];
    final mime = json['mime'];
    final size = json['size'];
    final width = json['width'];
    final height = json['height'];
    final seconds = json['seconds'];
    var thumb = json['thumb'];
    final name = json['name'];
    final album = json['album'];
    if (id is! String ||
        !RegExp(r'^[0-9a-f-]{36}$').hasMatch(id) ||
        key is! String ||
        key.length != 44 ||
        size is! int ||
        size <= 0 ||
        size > 250 * 1024 * 1024 ||
        width is! int ||
        height is! int ||
        width < 0 ||
        height < 0 ||
        width > 20000 ||
        height > 20000 ||
        (seconds != null && (seconds is! int || seconds < 0)) ||
        (name != null && (name is! String || name.length > 200)) ||
        mime is! String ||
        !(name != null
            ? _mime.hasMatch(mime)
            : (seconds == null ? photoTypes : videoTypes).contains(mime))) {
      return null;
    }
    try {
      base64.decode(key);
      if (thumb is! String || thumb.length > 24000) thumb = null;
      if (thumb is String) base64.decode(thumb);
    } on FormatException {
      return null;
    }
    return MediaRef(
      id: id,
      key: key,
      mime: mime,
      size: size,
      width: width,
      height: height,
      seconds: seconds as int?,
      thumb: thumb as String?,
      name: name == null ? null : safeFileName(name as String),
      album: album is String && album.length <= 40 ? album : null,
    );
  }
}
