// The statuses of the official accounts, shown like any other.

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/status_animation.dart';
import '../../core/widgets/status_preview.dart';
import '../../core/widgets/status_style.dart';
import '../../core/widgets/status_viewer.dart';
import '../../l10n/app_localizations.dart';
import '../channels/channels_repository.dart';
import '../stories/presentation/status_actions.dart' show ago;
import 'official.dart';

/// Those of one account, channel or group, oldest first.
typedef OfficialStories = ({
  /// The kind of official account, or the id of the channel.
  String key,

  /// Null for a channel or a public group.
  String? kind,
  String name,
  bool group,
  Uint8List? photo,
  List<OfficialStatus> posts,
  bool unseen,
});

List<OfficialStories> officialStories(
  List<OfficialStatus> statuses,
  Set<String> seen,
) {
  final by = <String, List<OfficialStatus>>{};
  for (final status in statuses) {
    (by[status.official ?? status.channelId] ??= []).add(status);
  }
  const first = [officialTeam, officialAds, officialAdmin];
  final keys = [
    for (final kind in first)
      if (by.containsKey(kind)) kind,
    ...by.keys.where((key) => !first.contains(key)),
  ];
  return [
    for (final key in keys)
      if (by[key]! case final posts)
        (
          key: key,
          kind: posts.last.official,
          name: posts.last.official == null
              ? posts.last.name
              : officialName(posts.last.official!),
          group: posts.last.group,
          photo: posts.last.photoBytes,
          posts: posts,
          unseen: posts.any((p) => !seen.contains(p.id)),
        ),
  ];
}

/// The latest of them, as it looks.
Widget officialPreview(OfficialStories stories, {double radius = 28}) {
  final last = stories.posts.last;
  return StatusPreview.published(
    text: last.text,
    background: last.style?.background ?? 0,
    font: last.style?.font ?? 0,
    media: last.media,
    unseen: stories.unseen,
    radius: radius,
  );
}

/// Nobody answers, likes or shares again an official status.
class _Actions extends ReelActions {
  const _Actions(this.container);

  final ProviderContainer container;

  @override
  void shown(Reel reel, ReelPart part) {
    container.read(seenOfficialProvider.notifier).add(part.id);
    container.read(channelsRepositoryProvider)?.seeStatus(part.id).ignore();
  }

  @override
  Future<String?> like(Reel reel, ReelPart part, bool liked) async => null;
  @override
  Future<String?> reply(Reel reel, ReelPart part, String text) async => null;
  @override
  Future<String?> repost(Reel reel, ReelPart part) async => null;
}

void viewOfficial(
  BuildContext context,
  WidgetRef ref,
  List<OfficialStories> stories, {
  int start = 0,
}) {
  final l10n = AppLocalizations.of(context);
  final seen = ref.read(seenOfficialProvider).value ?? const <String>{};
  final repository = ref.read(channelsRepositoryProvider)!;
  ReelPart part(OfficialStatus status) {
    final style = status.style;
    final font = (style?.font ?? 0).clamp(0, statusFonts.length - 1);
    final media = status.media;
    return ReelPart(
      id: status.id,
      ago: [
        if (status.official == officialAds) 'Publicité',
        ago(l10n, status.publishAt),
      ].join(' · '),
      text: status.text,
      media: media,
      loadMedia: media == null ? null : () => repository.mediaBytes(media),
      colors: statusColorsAt(style?.background ?? 0),
      font: statusFonts[font].$2,
      effect: TextEffect.values.asNameMap()[style?.effect] ?? TextEffect.none,
      motion: TextMotion.values.asNameMap()[style?.motion] ?? TextMotion.none,
    );
  }

  openReels(
    context,
    [
      for (final entry in stories)
        Reel(
          key: 'official:${entry.key}',
          name: entry.name,
          official: entry.kind,
          group: entry.group,
          image: entry.photo,
          avatar: entry.kind == null ? entry.name : null,
          photo: false,
          first: entry.posts
              .indexWhere((p) => !seen.contains(p.id))
              .clamp(0, entry.posts.length - 1),
          parts: [for (final post in entry.posts) part(post)],
        ),
    ],
    start,
    _Actions(ProviderScope.containerOf(context, listen: false)),
  );
}
