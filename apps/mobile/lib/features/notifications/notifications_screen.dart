import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../calls/data/call_tone.dart';
import '../channels/channels_repository.dart';
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../settings/preferences.dart';
import '../settings/presentation/settings_widgets.dart';
import 'background_row.dart';
import 'data/phone_sounds.dart';
import 'phone_sounds_screen.dart';

/// How often an unread message rings again, in minutes; 0 is never.
const repeatChoices = [0, 5, 10, 30, 60, 120, 240];

/// What can notify: each has its switch, most have settings of their own.
enum NotifyKind {
  private(Icons.account_circle_outlined),
  groups(Icons.group_outlined),
  channels(Icons.campaign_outlined),
  statuses(Icons.motion_photos_on_outlined),
  reactions(Icons.favorite_outline),
  requests(Icons.person_add_alt_outlined);

  const NotifyKind(this.icon);

  final IconData icon;

  /// Has a page: a sound, or places set aside.
  bool get detailed => this != reactions && this != requests;

  String label(AppLocalizations l10n) => switch (this) {
    private => l10n.privateChats,
    groups => l10n.tabGroups,
    channels => l10n.channelsKind,
    statuses => l10n.statusesKind,
    reactions => l10n.reactionsKind,
    requests => l10n.requestsKind,
  };

  bool on(Preferences p) => switch (this) {
    private => p.notifyChats,
    groups => p.notifyGroups,
    channels => p.notifyChannels,
    statuses => p.notifyStatuses,
    reactions => p.notifyReactions,
    requests => p.notifyRequests,
  };

  Preferences set(Preferences p, bool on) => switch (this) {
    private => p.copyWith(notifyChats: on),
    groups => p.copyWith(notifyGroups: on),
    channels => p.copyWith(notifyChannels: on),
    statuses => p.copyWith(notifyStatuses: on),
    reactions => p.copyWith(notifyReactions: on),
    requests => p.copyWith(notifyRequests: on),
  };
}

/// A place set aside from the notifications, and how to take it back.
typedef _Exception = ({String name, Future<void> Function() remove});

List<_Exception> _exceptions(WidgetRef ref, NotifyKind kind) {
  final prefs = ref.watch(preferencesProvider);
  List<Conversation> chats() => ref.watch(chatsProvider).conversations;
  Future<void> change(Preferences Function(Preferences now) next) => ref
      .read(preferencesProvider.notifier)
      .change(next(ref.read(preferencesProvider)));
  switch (kind) {
    case NotifyKind.private || NotifyKind.groups:
      return [
        for (final chat in chats())
          if (chat.isGroup == (kind == NotifyKind.groups) &&
              prefs.mutedChats.contains(chat.id))
            (
              name: chat.displayName,
              remove: () => change(
                (p) =>
                    p.copyWith(mutedChats: [...p.mutedChats]..remove(chat.id)),
              ),
            ),
      ];
    case NotifyKind.channels:
      return [
        for (final channel
            in ref.watch(myChannelsProvider).value ?? <Channel>[])
          if (channel.muted)
            (
              name: channel.name,
              remove: () async {
                await ref
                    .read(channelsRepositoryProvider)
                    ?.mute(channel.id, false);
                ref.invalidate(myChannelsProvider);
              },
            ),
      ];
    case NotifyKind.statuses:
      final all = chats();
      return [
        for (final key in prefs.statusMuted)
          (
            name:
                all
                    .where((c) => (c.isGroup ? c.id : c.peerId) == key)
                    .firstOrNull
                    ?.displayName ??
                '?',
            remove: () => change(
              (p) => p.copyWith(statusMuted: [...p.statusMuted]..remove(key)),
            ),
          ),
      ];
    case NotifyKind.reactions || NotifyKind.requests:
      return const [];
  }
}

String _soundName(
  AppLocalizations l10n,
  List<String> names,
  int chosen,
  Preferences prefs,
) => chosen >= ownSound
    ? prefs.ownSounds['$chosen'] ?? l10n.phoneSounds
    : chosen < 1 || chosen > names.length
    ? l10n.soundNone
    : names[chosen - 1];

/// Asks which of [names] to use, and plays it; 0 is silence. A file of the
/// phone may be picked too: its title is then kept with its number.
Future<(int, Map<String, String>)?> _pickSound(
  BuildContext context,
  WidgetRef ref,
  String title,
  List<String> names,
  int current,
  Future<void> Function(int) play, {
  bool ringtone = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final prefs = ref.read(preferencesProvider);
  const fromPhone = -1;
  final chosen = await showDialog<int>(
    context: context,
    builder: (dialog) => SimpleDialog(
      title: Text(title),
      children: [
        if (ref.read(phoneSoundsProvider) != null)
          ListTile(
            leading: const Icon(Icons.library_music_outlined),
            title: Text(l10n.phoneSoundPick),
            subtitle: current >= ownSound
                ? Text(_soundName(l10n, names, current, prefs))
                : null,
            trailing: current >= ownSound ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(dialog, fromPhone),
          ),
        for (var i = 0; i <= names.length; i++)
          ListTile(
            title: Text(_soundName(l10n, names, i, prefs)),
            trailing: i == current ? const Icon(Icons.check) : null,
            onTap: () {
              play(i).ignore();
              Navigator.pop(dialog, i);
            },
          ),
        // Their licence asks that the authors be named.
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Text(
            l10n.soundCredits,
            style: Theme.of(dialog).textTheme.bodySmall?.copyWith(fontSize: 10),
          ),
        ),
      ],
    ),
  );
  if (chosen == null) return null;
  if (chosen != fromPhone) return (chosen, prefs.ownSounds);
  if (!context.mounted) return null;
  final sound = await Navigator.of(context).push<PhoneSound>(
    MaterialPageRoute(builder: (_) => PhoneSoundsScreen(ringtone: ringtone)),
  );
  if (sound == null) return null;
  final tone = ownSound + sound.id;
  return (tone, {...prefs.ownSounds, '$tone': sound.title});
}

Future<T?> _choose<T>(
  BuildContext context,
  String title,
  Map<T, String> options,
  T current,
) => showDialog<T>(
  context: context,
  builder: (dialog) => SimpleDialog(
    title: Text(title),
    children: [
      for (final MapEntry(:key, :value) in options.entries)
        ListTile(
          title: Text(value),
          trailing: key == current ? const Icon(Icons.check) : null,
          onTap: () => Navigator.pop(dialog, key),
        ),
    ],
  ),
);

/// What the phone and the application say, and when.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    Future<void> set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    CardRow toggle(
      String label,
      bool value,
      Preferences Function(bool on) next, {
      String? hint,
    }) =>
        CardRow(label, hint: hint, on: value, onChanged: (on) => set(next(on)));

    String state(NotifyKind kind) {
      final on = kind.on(prefs);
      final aside = _exceptions(ref, kind).length;
      final said = on ? l10n.notifOn : l10n.notifOff;
      if (aside > 0) return '$said, ${l10n.exceptionCount(aside)}';
      return on && kind.detailed ? l10n.tapToChange : said;
    }

    final repeats = {
      for (final minutes in repeatChoices)
        minutes: minutes == 0
            ? l10n.never
            : minutes < 60
            ? l10n.minutesCount(minutes)
            : l10n.hoursCount(minutes ~/ 60),
    };

    return SectionPage(
      title: l10n.notifScreenTitle,
      children: [
        SettingsCard(
          title: l10n.notifFrom,
          note: l10n.allAccountsHint,
          children: [
            toggle(
              l10n.allAccounts,
              prefs.allAccounts,
              (on) => prefs.copyWith(allAccounts: on),
            ),
          ],
        ),
        SettingsCard(
          title: l10n.notifFor,
          note: l10n.notificationsClosedHint,
          children: [
            for (final kind in NotifyKind.values)
              CardRow(
                kind.label(l10n),
                icon: kind.icon,
                hint: state(kind),
                on: kind.on(prefs),
                onChanged: (on) => set(kind.set(prefs, on)),
                onTap: kind.detailed
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _KindScreen(kind),
                        ),
                      )
                    : () => set(kind.set(prefs, !kind.on(prefs))),
              ),
          ],
        ),
        SettingsCard(
          title: l10n.tabCalls,
          children: [
            CardRow(
              l10n.callVibrate,
              value: prefs.vibrateCalls ? l10n.byDefault : l10n.vibrateOff,
              onTap: () async {
                final chosen = await _choose(context, l10n.callVibrate, {
                  true: l10n.byDefault,
                  false: l10n.vibrateOff,
                }, prefs.vibrateCalls);
                if (chosen != null) {
                  await set(prefs.copyWith(vibrateCalls: chosen));
                }
              },
            ),
            CardRow(
              l10n.ringtoneLabel,
              value: _soundName(l10n, ringtoneNames, prefs.ringtone, prefs),
              onTap: () async {
                final chosen = await _pickSound(
                  context,
                  ref,
                  l10n.ringtoneLabel,
                  ringtoneNames,
                  prefs.ringtone,
                  previewRingtone,
                  ringtone: true,
                );
                if (chosen != null) {
                  final (tone, own) = chosen;
                  await set(prefs.copyWith(ringtone: tone, ownSounds: own));
                }
              },
            ),
          ],
        ),
        SettingsCard(
          title: l10n.counterTitle,
          note: l10n.counterNote,
          children: [
            toggle(
              l10n.badgeShow,
              prefs.badgeShown,
              (on) => prefs.copyWith(badgeShown: on),
            ),
            toggle(
              l10n.badgeMuted,
              prefs.badgeMuted,
              (on) => prefs.copyWith(badgeMuted: on),
            ),
            toggle(
              l10n.badgeMessages,
              prefs.badgeMessages,
              (on) => prefs.copyWith(badgeMessages: on),
            ),
          ],
        ),
        SettingsCard(
          title: l10n.inAppTitle,
          children: [
            toggle(
              l10n.inAppSounds,
              prefs.inAppSounds,
              (on) => prefs.copyWith(inAppSounds: on),
            ),
            toggle(
              l10n.inAppVibrate,
              prefs.inAppVibrate,
              (on) => prefs.copyWith(inAppVibrate: on),
            ),
            toggle(
              l10n.inAppPreview,
              prefs.notifyPreview,
              (on) => prefs.copyWith(notifyPreview: on),
              hint: l10n.notifyPreviewHint,
            ),
            toggle(
              l10n.chatSounds,
              prefs.chatSounds,
              (on) => prefs.copyWith(chatSounds: on),
            ),
            toggle(
              l10n.inAppBanner,
              prefs.inAppBanner,
              (on) => prefs.copyWith(inAppBanner: on),
              hint: l10n.inAppBannerHint,
            ),
          ],
        ),
        SettingsCard(
          title: l10n.eventsTitle,
          children: [
            toggle(
              l10n.contactJoined,
              prefs.notifyJoined,
              (on) => prefs.copyWith(notifyJoined: on),
              hint: l10n.contactJoinedHint,
            ),
            toggle(
              l10n.pinnedMessages,
              prefs.notifyPinned,
              (on) => prefs.copyWith(notifyPinned: on),
            ),
          ],
        ),
        BackgroundRow(
          builder: (awake) => SettingsCard(
            title: l10n.othersTitle,
            children: [
              ?awake,
              CardRow(
                l10n.repeatNotifications,
                hint: l10n.repeatHint,
                value: repeats[prefs.repeatMinutes] ?? repeats[0],
                onTap: () async {
                  final chosen = await _choose(
                    context,
                    l10n.repeatNotifications,
                    repeats,
                    prefs.repeatMinutes,
                  );
                  if (chosen != null) {
                    await set(prefs.copyWith(repeatMinutes: chosen));
                  }
                },
              ),
            ],
          ),
        ),
        SettingsCard(
          title: l10n.resetTitle,
          children: [
            CardRow(
              l10n.resetAll,
              hint: l10n.resetAllHint,
              onTap: () => _reset(context, ref),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.resetAll),
        content: Text(l10n.resetAllHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.resetTitle),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final muted = _exceptions(ref, NotifyKind.channels);
    await ref
        .read(preferencesProvider.notifier)
        .change(ref.read(preferencesProvider).resetNotifications());
    try {
      for (final channel in muted) {
        await channel.remove();
      }
    } on Exception {
      // Without network, a silenced channel stays so: it is still listed.
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.resetDone)));
  }
}

/// The settings of one kind: its switch, its sound and what is set aside.
class _KindScreen extends ConsumerWidget {
  const _KindScreen(this.kind);

  final NotifyKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    Future<void> set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    final group = kind == NotifyKind.groups;
    final sounds = kind == NotifyKind.private || group;
    final tone = group ? prefs.toneGroups : prefs.toneChats;
    final aside = _exceptions(ref, kind);
    return SectionPage(
      title: kind.label(l10n),
      children: [
        SettingsCard(
          note: kind == NotifyKind.channels ? l10n.sameSoundAsGroups : null,
          children: [
            CardRow(
              l10n.menuNotifications,
              on: kind.on(prefs),
              onChanged: (on) => set(kind.set(prefs, on)),
            ),
            if (sounds)
              CardRow(
                l10n.messageSound,
                value: _soundName(l10n, messageToneNames, tone, prefs),
                onTap: () async {
                  final chosen = await _pickSound(
                    context,
                    ref,
                    l10n.messageSound,
                    messageToneNames,
                    tone,
                    playMessageTone,
                  );
                  if (chosen == null) return;
                  final (picked, own) = chosen;
                  await set(
                    group
                        ? prefs.copyWith(toneGroups: picked, ownSounds: own)
                        : prefs.copyWith(toneChats: picked, ownSounds: own),
                  );
                },
              ),
            if (sounds)
              CardRow(
                l10n.notifyVibrate,
                on: group ? prefs.vibrateGroups : prefs.notifyVibrate,
                onChanged: (on) => set(
                  group
                      ? prefs.copyWith(vibrateGroups: on)
                      : prefs.copyWith(notifyVibrate: on),
                ),
              ),
          ],
        ),
        SettingsCard(
          title: l10n.exceptionsTitle,
          children: [
            if (aside.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: Text(l10n.noExceptions),
              ),
            for (final one in aside)
              CardRow(one.name, value: l10n.unmute, onTap: one.remove),
          ],
        ),
      ],
    );
  }
}
