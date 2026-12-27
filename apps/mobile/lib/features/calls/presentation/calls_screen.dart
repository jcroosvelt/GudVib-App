import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/empty_state.dart';
import '../../chats/chats_controller.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../data/calls_repository.dart';
import '../data/meetings_repository.dart';
import 'call_screen.dart';
import 'live_meeting_screens.dart';
import 'meeting_screens.dart';

class CallsScreen extends ConsumerWidget {
  const CallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(demoModeProvider)) return const _Calls();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);
    return ListView(
      padding: const EdgeInsets.only(top: 34, bottom: Spacing.m),
      children: [
        Center(
          // The picture has a light background: dark theme uses the icon.
          child: theme.brightness == Brightness.light
              ? Image.asset(
                  'assets/demo/call.png',
                  width: 230,
                  height: 121,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                )
              : Icon(Icons.phone_in_talk, size: 110, color: scheme.primary),
        ),
        const SizedBox(height: Spacing.s),
        Text(
          l10n.stayConnected,
          textAlign: TextAlign.center,
          style: bold.copyWith(fontSize: 21),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 6),
          child: Text(
            l10n.stayConnectedBody,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(36, Spacing.s, 36, Spacing.s),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: () => comingSoon(context),
            icon: const Icon(Icons.call),
            label: Text(l10n.newCall),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(36, 0, 36, Spacing.m),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: () => openMeetings(context),
            icon: const Icon(Icons.groups),
            label: const Text('Mode réunion'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: Spacing.m, right: Spacing.s),
          child: Row(
            children: [
              Expanded(child: Text(l10n.recentCalls, style: bold)),
              TextButton.icon(
                iconAlignment: IconAlignment.end,
                onPressed: () => comingSoon(context),
                icon: const Icon(Icons.chevron_right, size: 20),
                label: Text(l10n.seeAll),
              ),
            ],
          ),
        ),
        for (final call in Demo.calls)
          ListTile(
            leading: Avatar(
              call.name,
              radius: 24,
              group: call.name.startsWith('Groupe'),
            ),
            title: Text(call.name, style: bold.copyWith(fontSize: 15)),
            subtitle: Row(
              children: [
                Icon(
                  call.video ? Icons.videocam : Icons.call,
                  size: 16,
                  color: scheme.outline,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    call.detail,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            trailing: IconButton(
              tooltip: call.video ? l10n.videoCall : l10n.audioCall,
              color: scheme.primary,
              icon: Icon(
                call.video ? Icons.videocam_outlined : Icons.call,
                size: 27,
              ),
              onPressed: () => comingSoon(context),
            ),
          ),
      ],
    );
  }
}

/// The history of this account's calls, and the way to start one.
class _Calls extends ConsumerWidget {
  const _Calls();

  Future<void> _newCall(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final people = [
      for (final chat in ref.read(chatsProvider).conversations)
        if (!chat.isGroup) chat,
    ];
    final choice = await showModalBottomSheet<(String, bool)>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: people.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(Spacing.l),
                child: Text(l10n.noOneToCall, textAlign: TextAlign.center),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final chat in people)
                    ListTile(
                      leading: Avatar(
                        chat.displayName,
                        photo: false,
                        image: chat.photoBytes,
                      ),
                      title: Text(chat.displayName),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final video in [false, true])
                            IconButton(
                              tooltip: video ? l10n.videoCall : l10n.audioCall,
                              icon: Icon(video ? Icons.videocam : Icons.call),
                              onPressed: () =>
                                  Navigator.pop(sheet, (chat.id, video)),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
    if (choice == null || !context.mounted) return;
    await startCall(context, choice.$1, video: choice.$2);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);
    final calls = ref.watch(callsRepositoryProvider) != null;
    final meetings = ref.watch(meetingsRepositoryProvider) != null;
    final history = ref.watch(callHistoryProvider).value ?? const [];
    String detail(CallRecord call) {
      final what = switch (call.state) {
        'missed' when !call.outgoing => l10n.missedCall,
        'missed' => l10n.noAnswer,
        'declined' => l10n.declinedCall,
        _ => call.outgoing ? l10n.outgoingCall : l10n.incomingCall,
      };
      final length = call.seconds;
      return [
        what,
        dates.formatShortDate(call.startedAt),
        dates.formatTimeOfDay(TimeOfDay.fromDateTime(call.startedAt)),
        if (length != null)
          '${length ~/ 60}:${(length % 60).toString().padLeft(2, '0')}',
      ].join(' · ');
    }

    final empty = EmptyState(
      icon: Icons.call_outlined,
      title: l10n.callsEmptyTitle,
      body: calls ? l10n.noCallsYet : l10n.callsEmptyBody,
    );
    if (!calls && !meetings) return empty;
    return Column(
      children: [
        Expanded(
          child: history.isEmpty
              ? empty
              : RefreshIndicator(
                  onRefresh: () => ref.refresh(callHistoryProvider.future),
                  child: ListView(
                    // Clear of the wave of the header.
                    padding: const EdgeInsets.only(top: 34),
                    children: [
                      for (final call in history)
                        ListTile(
                          leading: Avatar(call.displayName, photo: false),
                          title: Text(
                            call.displayName,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: call.state == 'missed' && !call.outgoing
                                  ? scheme.error
                                  : null,
                            ),
                          ),
                          subtitle: Row(
                            spacing: 5,
                            children: [
                              Icon(
                                call.outgoing
                                    ? Icons.call_made
                                    : Icons.call_received,
                                size: 14,
                                color: call.state == 'ended'
                                    ? const Color(0xFF1FA855)
                                    : scheme.error,
                              ),
                              Flexible(
                                child: Text(
                                  detail(call),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            tooltip: call.video
                                ? l10n.videoCall
                                : l10n.audioCall,
                            color: scheme.primary,
                            icon: Icon(
                              call.video ? Icons.videocam : Icons.call,
                            ),
                            onPressed: () => startCall(
                              context,
                              call.chatId,
                              video: call.video,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(Spacing.m),
          child: Row(
            spacing: Spacing.s,
            children: [
              if (calls)
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: () => _newCall(context, ref),
                    icon: const Icon(Icons.add_call),
                    label: Text(l10n.newCall),
                  ),
                ),
              if (meetings)
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: () => openLiveMeetings(context),
                    icon: const Icon(Icons.groups),
                    label: Text(l10n.meetingMode),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
