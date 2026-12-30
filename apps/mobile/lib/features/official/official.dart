// The operator's two voices, followed by everyone: "Équipe GudVib" and
// "Annonces" (advertising). Their conversations are channels; their statuses
// are public too, and are not end-to-end encrypted.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../channels/channels_repository.dart';

const officialTeam = 'team';
const officialAds = 'ads';

/// Writes to one person at a time.
const officialAdmin = 'admin';

/// Proper names, the same in every language.
String officialName(String kind) => switch (kind) {
  officialAds => 'Annonces',
  officialAdmin => '@admin',
  _ => 'Équipe GudVib',
};

/// Red, so that nobody takes another account for one of these.
class OfficialBadge extends StatelessWidget {
  const OfficialBadge({this.size = 16, super.key});

  final double size;

  static const colour = Color(0xFFE0202B);

  @override
  Widget build(BuildContext context) => Icon(
    Icons.verified,
    size: size,
    color: colour,
    semanticLabel: 'Compte officiel',
  );
}

/// The GudVib mark for the team, a megaphone for advertising.
class OfficialAvatar extends StatelessWidget {
  const OfficialAvatar(
    this.kind, {
    this.radius = 28,
    this.ring = false,
    super.key,
  });

  final String kind;
  final double radius;

  /// Coloured ring: an unseen status.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget avatar = kind == officialAdmin
        ? CircleAvatar(
            radius: radius,
            backgroundColor: const Color(0xFF12305E),
            foregroundColor: Colors.white,
            child: Icon(Icons.support_agent, size: radius * 1.15),
          )
        : kind == officialAds
        ? CircleAvatar(
            radius: radius,
            backgroundColor: const Color(0xFFE2761B),
            foregroundColor: Colors.white,
            child: Icon(Icons.campaign, size: radius * 1.15),
          )
        : Container(
            width: radius * 2,
            height: radius * 2,
            padding: EdgeInsets.all(radius * 0.28),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Image.asset('assets/brand/mark.png'),
          );
    if (ring) {
      avatar = Container(
        padding: const EdgeInsets.all(2.5),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [Color(0xFFFF9A2E), Color(0xFF0B45E6)],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.surface,
          ),
          child: avatar,
        ),
      );
    }
    return ExcludeSemantics(child: avatar);
  }
}

/// A set of ids remembered on this device: what was closed or seen.
class LocalIds extends AsyncNotifier<Set<String>> {
  LocalIds(this.key);

  final String key;

  @override
  Future<Set<String>> build() async {
    final stored = await ref.read(accountStoreProvider).read(key);
    return {...?stored?.split(',')};
  }

  Future<void> add(String id) async {
    final ids = [...?state.value];
    if (ids.contains(id)) return;
    ids.add(id);
    // Only the latest are kept: older ones are gone from the server.
    final kept = ids.skip(ids.length > 100 ? ids.length - 100 : 0);
    state = AsyncData({...kept});
    await ref.read(accountStoreProvider).write(key, kept.join(','));
  }
}

final seenOfficialProvider = AsyncNotifierProvider<LocalIds, Set<String>>(
  () => LocalIds('seen_official'),
);

/// Their conversations, the team's first.
final officialChannelsProvider = Provider.autoDispose<List<Channel>>((ref) {
  final channels = ref.watch(myChannelsProvider).value ?? const <Channel>[];
  return [
    for (final kind in const [officialTeam, officialAds, officialAdmin])
      for (final channel in channels)
        if (channel.official == kind) channel,
  ];
});

/// Their statuses of the moment, read again every minute.
final officialStatusesProvider =
    FutureProvider.autoDispose<List<OfficialStatus>>((ref) async {
      final repository = ref.watch(channelsRepositoryProvider);
      if (repository == null) return const [];
      final again = Timer(const Duration(minutes: 1), () {
        ref.invalidate(myChannelsProvider);
        ref.invalidateSelf();
      });
      ref.onDispose(again.cancel);
      try {
        return await repository.statuses();
      } on AuthFailure {
        return const [];
      }
    }, retry: (_, _) => null);
