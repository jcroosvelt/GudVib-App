import '../../media/data/media_models.dart';

/// How this device reaches the network right now.
enum NetworkKind { wifi, mobile, roaming, none }

/// When calls send less, to spare data.
enum CallSaver {
  never,
  roaming,
  mobile,
  always;

  bool applies(NetworkKind network) => switch (this) {
    never => false,
    roaming => network == NetworkKind.roaming,
    mobile => network == NetworkKind.mobile || network == NetworkKind.roaming,
    always => true,
  };
}

/// The sizes offered, in megabytes.
const mediaSizes = [1, 3, 5, 15, 50, 100, 250];

/// What one automatic choice lets through: which kinds, and how big.
class MediaRules {
  const MediaRules({
    this.on = true,
    this.photos = true,
    this.videos = false,
    this.files = false,
    this.maxMb = 1,
  });

  final bool on;
  final bool photos;
  final bool videos;
  final bool files;

  /// Limit of videos and documents; photos are small already.
  final int maxMb;

  bool allows(MediaRef ref) {
    if (!on) return false;
    if (!ref.file && !ref.video) return photos;
    final wanted = ref.file ? files : videos;
    return wanted && ref.size <= maxMb * 1024 * 1024;
  }

  MediaRules copyWith({
    bool? on,
    bool? photos,
    bool? videos,
    bool? files,
    int? maxMb,
  }) => MediaRules(
    on: on ?? this.on,
    photos: photos ?? this.photos,
    videos: videos ?? this.videos,
    files: files ?? this.files,
    maxMb: maxMb ?? this.maxMb,
  );

  Map<String, Object> toJson() => {
    'on': on,
    'photos': photos,
    'videos': videos,
    'files': files,
    'maxMb': maxMb,
  };

  static MediaRules fromJson(Object? json, MediaRules otherwise) => json is Map
      ? MediaRules(
          on: json['on'] == true,
          photos: json['photos'] == true,
          videos: json['videos'] == true,
          files: json['files'] == true,
          maxMb: json['maxMb'] is int ? json['maxMb'] as int : otherwise.maxMb,
        )
      : otherwise;
}

/// What is downloaded without asking, to begin with.
const mobileDownloads = MediaRules(files: true);
const wifiDownloads = MediaRules(videos: true, files: true, maxMb: 15);
const roamingDownloads = MediaRules();

/// What goes to the gallery, to begin with.
const galleryKeeps = MediaRules(videos: true, maxMb: 100);
