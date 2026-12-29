// The "live now" part of the status tab.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../../chats/chats_controller.dart';
import '../data/lives_repository.dart';
import 'live_screen.dart';
import 'live_setup_screen.dart';
import 'live_stage.dart';

class LiveCard {
  const LiveCard({
    required this.name,
    required this.title,
    required this.video,
    required this.avatar,
    required this.onTap,
  });

  final String name;
  final String title;
  final bool video;
  final Widget avatar;
  final VoidCallback onTap;
}

/// The heading with "go live", then those on air.
class LiveStrip extends StatelessWidget {
  const LiveStrip({super.key, required this.cards, required this.onStart});

  final List<LiveCard> cards;
  final VoidCallback onStart;

  Widget _card(AppLocalizations l10n, LiveCard card) => Semantics(
    button: true,
    label: '${l10n.liveNow} : ${card.name}',
    child: SizedBox(
      width: 164,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: liveBack,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: card.onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      card.avatar,
                      const Spacer(),
                      Icon(
                        card.video ? Icons.videocam : Icons.mic,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),
                  const Spacer(),
                  const LiveBadge(),
                  const SizedBox(height: 6),
                  Text(
                    card.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (card.title.isNotEmpty)
                    Text(
                      card.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.liveNow,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.sensors),
                label: Text(l10n.startLive),
              ),
            ],
          ),
        ),
        if (cards.isNotEmpty)
          SizedBox(
            height: 148 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: cards.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _card(l10n, cards[i]),
            ),
          ),
      ],
    );
  }
}

class LiveSection extends ConsumerWidget {
  const LiveSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatsProvider);
    final onAir = ref.watch(liveNowProvider).value ?? const [];
    return LiveStrip(
      onStart: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => LiveSetupScreen(
            audience: ref.read(chatsProvider.notifier).statusTargets().length,
            onStart: (setup, video, title) {
              final chatIds = ref.read(chatsProvider.notifier).statusTargets();
              Navigator.of(setup).pop();
              hostLive(context, video: video, title: title, chatIds: chatIds);
            },
          ),
        ),
      ),
      cards: [
        for (final (:invite, startedAt: _) in onAir)
          if (chats.byId(invite.chatId) case final chat?)
            LiveCard(
              name: chat.displayName,
              title: invite.title,
              video: invite.video,
              avatar: PersonAvatar(chat.username, chat.displayName, radius: 20),
              onTap: () => watchLive(context, invite),
            ),
      ],
    );
  }
}
