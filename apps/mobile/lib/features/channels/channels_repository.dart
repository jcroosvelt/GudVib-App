import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../demo/demo_mode.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/remote_auth_repository.dart';
import '../browser/link_preview.dart';
import '../media/data/media_cipher.dart';
import '../media/data/media_models.dart';
import '../media/data/sealed_upload.dart';
import '../media/data/media_shelf.dart';
import '../../core/storage/blob_store.dart';
import '../auth/data/session_store.dart';
import '../official/demo_channels.dart';

Uint8List? _decoded(String photo) {
  try {
    return photo.isEmpty ? null : base64.decode(photo);
  } on FormatException {
    return null;
  }
}

/// A public broadcast. Not encrypted end to end: the server reads it.
class Channel {
  Channel.fromJson(Map<String, Object?> json)
    : id = json['id']! as String,
      group = json['kind'] == 'group',
      official = json['official'] as String?,
      handle = json['handle'] as String?,
      name = json['name']! as String,
      description = json['description'] as String? ?? '',
      photo = json['photo'] as String? ?? '',
      verified = json['verified'] == true,
      commentsEnabled = json['commentsEnabled'] == true,
      reactionsEnabled = json['reactionsEnabled'] == true,
      forwardingAllowed = json['forwardingAllowed'] == true,
      adult = json['adult'] == true,
      ownerAnonymous = json['ownerAnonymous'] == true,
      subscribers = json['subscribers'] as int? ?? 0,
      role = json['role'] as String?,
      muted = json['muted'] == true,
      unread = json['unread'] as int? ?? 0,
      lastText = json['lastText'] as String?,
      lastAt = DateTime.tryParse(json['lastAt'] as String? ?? '')?.toLocal();

  final String id;

  /// `team`, `ads` or `admin` for the operator's own accounts.
  final String? official;

  /// A public group: every member writes, and is named.
  final bool group;

  final String? handle;
  final String name;
  final String description;

  /// A small square picture, base64.
  final String photo;
  late final Uint8List? photoBytes = _decoded(photo);
  final bool verified;
  final bool commentsEnabled;
  final bool reactionsEnabled;
  final bool forwardingAllowed;

  /// Reserved to adults by those who run it.
  final bool adult;

  /// Its owner is shown to the others as "Admin".
  final bool ownerAnonymous;
  final int subscribers;

  /// `owner`, `admin`, `subscriber`, or null before subscribing.
  final String? role;
  final bool muted;
  final int unread;

  /// The latest publication, if any.
  final String? lastText;
  final DateTime? lastAt;

  bool get runs => role == 'owner' || role == 'admin';
}

class ChannelPost {
  ChannelPost.fromJson(Map<String, Object?> json)
    : id = json['id']! as String,
      text = json['text']! as String,
      author = json['author'] as String?,
      authorUsername = json['authorUsername'] as String?,
      authorColor = json['authorColor'] as int? ?? 0,
      mine = json['mine'] == true,
      publishAt = DateTime.parse(json['publishAt']! as String).toLocal(),
      scheduled = json['scheduled'] == true,
      edited = json['edited'] == true,
      pinned = json['pinned'] == true,
      views = json['views'] as int? ?? 0,
      comments = json['comments'] as int? ?? 0,
      commentsEnabled = json['commentsEnabled'] == true,
      reactions = [
        for (final r in json['reactions'] as List? ?? const [])
          ((r as Map)['emoji'] as String, r['count'] as int),
      ],
      myReaction = json['myReaction'] as String? ?? '',
      preview = LinkPreview.fromJson(json['preview']),
      media = MediaRef.fromJson(json['media']);

  final String id;
  final String text;

  /// Who signed it, if it is signed.
  final String? author;

  /// Their pseudo, in a group only.
  final String? authorUsername;
  final int authorColor;
  final bool mine;
  final DateTime publishAt;
  final bool scheduled;
  final bool edited;
  final bool pinned;
  final int views;
  final int comments;
  final bool commentsEnabled;
  final List<(String, int)> reactions;
  final String myReaction;

  /// Made by the publisher's device.
  final LinkPreview? preview;

  /// A photo, a video, a voice note or a document.
  final MediaRef? media;
}

/// How a text status looks.
typedef OfficialStyle = ({
  int background,
  int font,
  String effect,
  String motion,
});

/// A status of an official account.
class OfficialStatus {
  OfficialStatus.fromJson(Map<String, Object?> json)
    : id = json['id']! as String,
      channelId = json['channelId'] as String? ?? '',
      official = json['official'] as String?,
      name = json['name'] as String? ?? '',
      group = json['group'] == true,
      photoBytes = _decoded(json['photo'] as String? ?? ''),
      text = json['text'] as String? ?? '',
      media = MediaRef.fromJson(json['media']),
      style = switch (json['style']) {
        final Map<dynamic, dynamic> s => (
          background: s['background'] as int? ?? 0,
          font: s['font'] as int? ?? 0,
          effect: s['effect'] as String? ?? 'none',
          motion: s['motion'] as String? ?? 'none',
        ),
        _ => null,
      },
      publishAt = DateTime.parse(json['publishAt']! as String).toLocal(),
      until = DateTime.parse(json['until']! as String).toLocal(),
      views = json['views'] as int?;

  final String id;
  final String channelId;

  /// Null for a channel or a public group followed.
  final String? official;
  final String name;
  final bool group;
  final Uint8List? photoBytes;
  final String text;
  final MediaRef? media;
  final OfficialStyle? style;
  final DateTime publishAt;
  final DateTime until;

  /// Told to administrators only.
  final int? views;
}

/// Comments carry no name: readers never learn who else follows a channel.
class ChannelComment {
  ChannelComment.fromJson(Map<String, Object?> json)
    : id = json['id']! as String,
      text = json['text']! as String,
      replyTo = json['replyTo'] as String?,
      mine = json['mine'] == true,
      staff = json['staff'] == true;

  final String id;
  final String text;
  final String? replyTo;
  final bool mine;

  /// Written by those who run the channel.
  final bool staff;
}

/// An owner or administrator: the only people of a channel ever named.
class ChannelAdmin {
  ChannelAdmin.fromJson(Map<String, Object?> json)
    : displayName = json['displayName']! as String,
      username = json['username']! as String,
      owner = json['role'] == 'owner';

  final String displayName;
  final String username;
  final bool owner;
}

const channelReactions = ['👍', '❤️', '😂', '😮', '😢', '🙏'];
const channelReportReasons = [
  'spam',
  'abuse',
  'illegal',
  'sexual',
  'violence',
  'other',
];

/// The channels of the server. Calls throw [AuthFailure].
class ChannelsRepository {
  ChannelsRepository(this._session, this._blobs);

  final RemoteAuthRepository _session;
  final BlobStore _blobs;

  /// The GudVib folders of the phone, null where there are none.
  MediaShelf? shelf;

  Future<Map<String, Object?>> _get(String path, [Map<String, String>? query]) {
    Future<Map<String, Object?>> ask(String token) =>
        _session.client.getJson(path, query: query, token: token);
    // What was read stays readable without a network. Searches and the
    // passing links to files are not worth keeping.
    return query == null && !path.startsWith('media/')
        ? _session.cached(path, ask)
        : _session.authorised(ask);
  }

  Future<Map<String, Object?>> _post(
    String path, [
    Map<String, Object?>? body,
  ]) => _session.authorised(
    (token) => _session.client.postJson(path, body: body, token: token),
  );

  Future<Map<String, Object?>> _patch(String path, Map<String, Object?> body) =>
      _session.authorised(
        (token) => _session.client.patchJson(path, body: body, token: token),
      );

  Future<Map<String, Object?>> _put(String path, Map<String, Object?> body) =>
      _session.authorised(
        (token) => _session.client.putJson(path, body: body, token: token),
      );

  Future<void> _delete(String path) => _session.authorised(
    (token) => _session.client.deleteJson(path, token: token),
  );

  static List<Channel> _channels(Map<String, Object?> json) => [
    for (final c in json['channels'] as List? ?? const [])
      Channel.fromJson((c as Map).cast()),
  ];

  static List<ChannelComment> _comments(Map<String, Object?> json) => [
    for (final c in json['comments'] as List? ?? const [])
      ChannelComment.fromJson((c as Map).cast()),
  ];

  Future<List<Channel>> mine() async => _channels(await _get('channels'));

  /// [group] narrows to public groups or to channels; [adult] also shows
  /// those reserved to adults.
  Future<List<Channel>> discover(
    String query, {
    bool? group,
    bool adult = false,
  }) async => _channels(
    await _get('channels/discover', {
      'q': query,
      if (adult) 'adult': 'true',
      if (group != null) 'kind': group ? 'group' : 'channel',
    }),
  );

  Future<List<ChannelAdmin>> admins(String id) async => [
    for (final a
        in (await _get('channels/$id/admins'))['admins'] as List? ?? const [])
      ChannelAdmin.fromJson((a as Map).cast()),
  ];

  /// The channel and its latest publications as last read on this phone, to
  /// show them at once.
  Future<(Channel, List<ChannelPost>, bool)?> peek(String id) async {
    final channel = await _session.peek('channels/$id');
    final posts = await _session.peek('channels/$id/posts');
    if (channel == null || posts == null) return null;
    return (
      Channel.fromJson(channel),
      [
        for (final p in posts['items'] as List? ?? const [])
          ChannelPost.fromJson((p as Map).cast()),
      ],
      posts['more'] == true,
    );
  }

  Future<Channel> read(String id) async =>
      Channel.fromJson(await _get('channels/$id'));

  Future<Channel> create(
    String name,
    String description,
    String handle, {
    bool group = false,
    bool adult = false,
    bool anonymous = false,
  }) async => Channel.fromJson(
    await _post('channels', {
      if (adult) 'adult': true,
      if (anonymous) 'ownerAnonymous': true,
      if (group) 'kind': 'group',
      'name': name,
      'description': description,
      'handle': handle,
    }),
  );

  Future<Channel> update(String id, Map<String, Object?> changes) async =>
      Channel.fromJson(await _patch('channels/$id', changes));

  Future<void> remove(String id) => _delete('channels/$id');

  Future<Channel> subscribe(String id) async =>
      Channel.fromJson(await _post('channels/$id/subscription'));

  Future<void> unsubscribe(String id) => _delete('channels/$id/subscription');

  Future<void> mute(String id, bool muted) =>
      _put('channels/$id/mute', {'muted': muted});

  Future<void> setRole(String id, String username, String role) => _put(
    'channels/$id/members/${Uri.encodeComponent(username)}/role',
    {'role': role},
  );

  /// Puts a member out of a public group for good.
  Future<void> expel(String id, String username) =>
      _delete('channels/$id/members/${Uri.encodeComponent(username)}');

  /// The newest first; [before] asks for older ones.
  Future<(List<ChannelPost>, bool)> posts(String id, [DateTime? before]) async {
    final json = await _get(
      'channels/$id/posts',
      before == null ? null : {'before': before.toUtc().toIso8601String()},
    );
    return (
      [
        for (final p in json['posts'] as List? ?? const [])
          ChannelPost.fromJson((p as Map).cast()),
      ],
      json['more'] == true,
    );
  }

  Future<void> publish(
    String id,
    String text, {
    required bool signed,
    required bool comments,
    DateTime? at,
    LinkPreview? preview,
    MediaRef? media,
    int? statusDays,
    OfficialStyle? style,
    String? clientId,
  }) => _post('channels/$id/posts', {
    'clientId': ?clientId,
    'statusDays': ?statusDays,
    if (style != null)
      'statusStyle': {
        'background': style.background,
        'font': style.font,
        'effect': style.effect,
        'motion': style.motion,
      },
    'text': text,
    'media': ?media?.toJson(),
    'signed': signed,
    'commentsEnabled': comments,
    'publishAt': ?at?.toUtc().toIso8601String(),
    'preview': ?preview?.toJson(),
  });

  /// "@admin", which only those who run it may ask for by itself.
  Future<Channel> adminAccount() async =>
      Channel.fromJson(await _get('channels/official/admin'));

  Future<List<OfficialStatus>> statuses() async {
    // Asks for those of channels and groups too, which an older application
    // could not read.
    final answer = await _session.cached(
      'channels/official/statuses',
      (token) => _session.client.getJson(
        'channels/official/statuses',
        query: {'places': 'true'},
        token: token,
      ),
    );
    return [
      for (final s in answer['items'] as List? ?? const [])
        OfficialStatus.fromJson((s as Map).cast()),
    ];
  }

  Future<void> seeStatus(String id) =>
      _post('channels/official/statuses/$id/view');

  /// Files known to be on this device already.
  final _held = <String>{};

  String _fileKey(String id) => 'gudvib.post.$id';

  /// Stores a file to publish. What opens it goes with the publication: anyone
  /// who may read the channel may read it.
  Future<MediaRef> upload(MediaDraft draft) async {
    if (draft.bytes.length > maxMediaBytes) {
      throw AuthFailure(AuthFailureReason.server, 413);
    }
    final (:sealed, :key) = await sealMedia(draft.bytes);
    final id = await sendSealed(
      _session,
      sealed,
      purpose: 'post',
      chatIds: const [],
    );
    await _blobs.put(_fileKey(id), sealed);
    _held.add(id);
    return MediaRef(
      id: id,
      key: base64.encode(key),
      mime: draft.mime,
      size: draft.bytes.length,
      width: draft.width,
      height: draft.height,
      seconds: draft.seconds,
      thumb: draft.thumb == null ? null : base64.encode(draft.thumb!),
      name: draft.name,
    );
  }

  /// The file in clear, from this device or from the server while it has it.
  /// What was once read stays on the device. Null when it is gone or does not
  /// match its key.
  Future<Uint8List?> mediaBytes(MediaRef ref) async {
    final filed = await shelf?.read(ref.id, size: ref.size);
    if (filed != null) return filed;
    final kept = await _blobs.get(_fileKey(ref.id));
    final key = base64.decode(ref.key);
    if (kept != null) return openMedia(kept, key, ref.size);
    try {
      final link = await _get('media/${ref.id}');
      late Uint8List sealed;
      await _session.authorised((_) async {
        sealed = await _session.client.getBytes(link['url']! as String);
        return const {};
      });
      final clear = await openMedia(sealed, key, ref.size);
      if (clear != null) {
        await _blobs.put(_fileKey(ref.id), sealed);
        _held.add(ref.id);
      }
      return clear;
    } on AuthFailure catch (error) {
      if (error.status == 404) return null;
      rethrow;
    }
  }

  /// Whether this device already has a publication's file.
  Future<bool> hasFile(MediaRef ref) async {
    if (await shelf?.has(ref.id) == true) return true;
    if (_held.contains(ref.id)) return true;
    if (await _blobs.get(_fileKey(ref.id)) == null) return false;
    _held.add(ref.id);
    return true;
  }

  /// Brings a publication's file to this device before the server drops it,
  /// when [allowed]. True when it is here.
  Future<bool> keepFile(MediaRef ref, {required bool allowed}) async {
    try {
      if (await hasFile(ref)) return true;
      return allowed && await mediaBytes(ref) != null;
    } on Exception {
      // Another time.
      return false;
    }
  }

  /// Moves a publication's file into the phone's folders, out of the gallery
  /// when [private].
  Future<void> shelve(MediaRef ref, {required bool private}) async {
    final shelf = this.shelf;
    if (shelf == null) return;
    try {
      if (await shelf.has(ref.id)) return;
      final sealed = await _blobs.get(_fileKey(ref.id));
      if (sealed == null) return;
      final clear = await openMedia(sealed, base64.decode(ref.key), ref.size);
      if (clear == null) return;
      final kind = kindOf(ref);
      if (await shelf.put(
        ref.id,
        clear,
        kind: kind,
        mime: ref.mime,
        name: ref.name,
        private: private && kind.inGallery,
      )) {
        await _blobs.delete(_fileKey(ref.id));
        _held.remove(ref.id);
      }
    } on Exception {
      // It stays readable inside the application.
    }
  }

  Future<void> edit(
    String id,
    String post, {
    String? text,
    bool? pinned,
    bool? comments,
  }) => _patch('channels/$id/posts/$post', {
    'text': ?text,
    'pinned': ?pinned,
    'commentsEnabled': ?comments,
  });

  Future<void> deletePost(String id, String post) =>
      _delete('channels/$id/posts/$post');

  Future<ChannelPost> react(String id, String post, String emoji) async =>
      ChannelPost.fromJson(
        await _put('channels/$id/posts/$post/reaction', {'emoji': emoji}),
      );

  Future<List<ChannelComment>> comments(String id, String post) async =>
      _comments(await _get('channels/$id/posts/$post/comments'));

  Future<List<ChannelComment>> comment(
    String id,
    String post,
    String text, [
    String? replyTo,
  ]) async => _comments(
    await _post('channels/$id/posts/$post/comments', {
      'text': text,
      'replyTo': ?replyTo,
    }),
  );

  Future<void> deleteComment(String id, String comment) =>
      _delete('channels/$id/comments/$comment');

  Future<void> report(String id, String reason, [String? post]) =>
      _post('channels/$id/reports', {'reason': reason, 'postId': ?post});
}

/// Null without a server session; the demonstration has its own.
final channelsRepositoryProvider = Provider<ChannelsRepository?>((ref) {
  if (ref.watch(demoModeProvider)) return DemoChannelsRepository();
  final session = ref.watch(authRepositoryProvider);
  return session is RemoteAuthRepository
      ? (ChannelsRepository(session, deviceBlobs(const SecureSessionStore()))
          ..shelf = MediaShelf())
      : null;
});

final myChannelsProvider = FutureProvider.autoDispose<List<Channel>>(
  (ref) async => await ref.watch(channelsRepositoryProvider)?.mine() ?? [],
  retry: retryWhileUnreachable,
);
