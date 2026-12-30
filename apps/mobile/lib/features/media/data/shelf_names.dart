import 'media_models.dart';

/// One folder of the phone's files for each kind of media.
enum MediaKind {
  photo('GudVib Photos', 'IMG'),
  video('GudVib Vidéos', 'VID'),
  audio('GudVib Audios', 'AUD'),
  document('GudVib Documents', 'DOC'),
  voice('GudVib Messages vocaux', 'VOC');

  const MediaKind(this.folder, this.prefix);

  final String folder;

  /// Starts the names given here.
  final String prefix;

  /// Whether the gallery of the phone may list what the folder holds.
  bool get inGallery => this == photo || this == video;

  /// Never listed by the gallery or the music player.
  bool get hidden => this == document || this == voice;
}

/// What is sent as a file is a document, even when it is a picture.
MediaKind kindOf(MediaRef ref) {
  if (ref.file) {
    return ref.mime.startsWith('audio/') ? MediaKind.audio : MediaKind.document;
  }
  return ref.mime.startsWith('video/') ? MediaKind.video : MediaKind.photo;
}

String extensionOf(String mime) {
  final known = switch (mime) {
    'image/jpeg' => 'jpg',
    'video/quicktime' => 'mov',
    'audio/mpeg' => 'mp3',
    'audio/mp4' => 'm4a',
    _ => mime.split('/').last.split(';').first,
  };
  return RegExp(r'^[a-z0-9]{1,5}$').hasMatch(known) ? known : 'bin';
}

/// The name of a file in its folder: the one it was sent with when it has
/// one, else made of the kind and the moment.
String shelfName(MediaKind kind, String mime, DateTime at, [String? given]) {
  if (given != null) {
    // A memory card refuses these.
    return safeFileName(given).replaceAll(RegExp(r'[:*?"<>|]'), '_');
  }
  String two(int n) => '$n'.padLeft(2, '0');
  return '${kind.prefix}-${at.year}${two(at.month)}${two(at.day)}'
      '-${two(at.hour)}${two(at.minute)}${two(at.second)}.${extensionOf(mime)}';
}
