import 'dart:convert';
import 'dart:typed_data';

/// Largest file without Premium, and longest video in a status.
const maxMediaBytes = 100 * 1024 * 1024;
const maxStatusVideoSeconds = 5 * 60;

const photoTypes = ['image/jpeg'];
const videoTypes = ['video/mp4', 'video/webm', 'video/quicktime'];

/// A photo or a video ready to send.
class MediaDraft {
  const MediaDraft({
    required this.bytes,
    required this.mime,
    required this.width,
    required this.height,
    this.seconds,
    this.thumb,
  });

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
  });

  final String id;
  final String key;
  final String mime;
  final int size;
  final int width;
  final int height;
  final int? seconds;
  final String? thumb;

  bool get video => seconds != null;

  /// What lists, quotes and exports show.
  String get label {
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
        !(seconds == null ? photoTypes : videoTypes).contains(mime)) {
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
      mime: mime! as String,
      size: size,
      width: width,
      height: height,
      seconds: seconds as int?,
      thumb: thumb as String?,
    );
  }
}
