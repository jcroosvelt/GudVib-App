import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../l10n/app_localizations.dart';
import '../../../demo/demo_mode.dart';
import '../../preview/preview_screens.dart';
import '../../chats/data/voice_recorder.dart';
import '../../chats/presentation/chats_screen.dart';
import '../preferences.dart';
import 'history_screen.dart';
import 'settings_widgets.dart';
import '../../channels/adult.dart';

/// What conversations do: gestures, links, media and sounds.
class ChatsSection extends ConsumerWidget {
  const ChatsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final demo = ref.watch(demoModeProvider);
    final prefs = ref.watch(preferencesProvider);
    void set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    CardRow toggle(
      String label,
      bool value,
      Preferences Function(bool on) next, {
      String? hint,
    }) =>
        CardRow(label, hint: hint, on: value, onChanged: (on) => set(next(on)));
    final units = {
      DistanceUnit.auto: l10n.unitsAuto,
      DistanceUnit.kilometres: l10n.unitsKm,
      DistanceUnit.miles: l10n.unitsMiles,
    };
    return SectionPage(
      title: l10n.tabChats,
      children: [
        SettingsCard(
          title: l10n.swipeTitle,
          note: l10n.swipeHint,
          children: [_SwipePicker(prefs: prefs, set: set)],
        ),
        SettingsCard(
          children: [
            CardRow(
              l10n.ownBrowser,
              hint: l10n.ownBrowserHint,
              icon: Icons.public,
              on: prefs.ownBrowser,
              onChanged: (on) => set(prefs.copyWith(ownBrowser: on)),
            ),
            if (!demo) ...[
              CardRow(
                l10n.chatHistory,
                icon: Icons.history,
                onTap: () => openSection(context, const HistoryScreen()),
              ),
              CardRow(
                l10n.favorites,
                icon: Icons.star_outline,
                onTap: () => context.go(Routes.favorites),
              ),
            ],
          ],
        ),
        SettingsCard(
          title: l10n.mediaSounds,
          children: [
            toggle(
              l10n.tapForNext,
              prefs.tapForNext,
              (on) => prefs.copyWith(tapForNext: on),
              hint: l10n.tapForNextHint,
            ),
            toggle(
              l10n.raiseToListen,
              prefs.raiseToListen,
              (on) => prefs.copyWith(raiseToListen: on),
              hint: l10n.raiseToListenHint,
            ),
            toggle(
              l10n.raiseToTalk,
              prefs.raiseToTalk,
              (on) => prefs.copyWith(raiseToTalk: on),
              hint: l10n.raiseToTalkHint,
            ),
            toggle(
              l10n.pauseForRecording,
              prefs.pauseForRecording,
              (on) => prefs.copyWith(pauseForRecording: on),
            ),
            toggle(
              l10n.pauseForVoice,
              prefs.pauseForVoice,
              (on) => prefs.copyWith(pauseForVoice: on),
            ),
            CardRow(
              l10n.microphone,
              value: prefs.microphone.isEmpty ? l10n.microphoneAuto : null,
              hint: prefs.microphone.isEmpty ? null : prefs.microphone,
              onTap: () => _chooseMicrophone(context, prefs, set),
            ),
          ],
        ),
        if (demo)
          SettingsCard(
            children: [
              CardRow(
                'Autocollants et emojis',
                icon: Icons.emoji_emotions_outlined,
                onTap: () => comingSoon(context),
              ),
              CardRow(
                'Listes de diffusion',
                icon: Icons.campaign,
                onTap: () => openPreview(context, const BroadcastPreview()),
              ),
            ],
          ),
        SettingsCard(
          title: l10n.otherSettings,
          children: [
            toggle(
              l10n.directShare,
              prefs.directShare,
              (on) => prefs.copyWith(directShare: on),
              hint: l10n.directShareHint,
            ),
            CardRow(
              l10n.showAdult,
              hint: l10n.showAdultHint,
              on: prefs.showAdult,
              onChanged: (on) async {
                if (on && !await ensureAdult(context, ref)) return;
                if (context.mounted) set(prefs.copyWith(showAdult: on));
              },
            ),
            toggle(
              l10n.enterSends,
              prefs.enterSends,
              (on) => prefs.copyWith(enterSends: on),
            ),
            CardRow(
              l10n.distanceUnits,
              value: units[prefs.distanceUnit],
              onTap: () async {
                final unit = await showDialog<DistanceUnit>(
                  context: context,
                  builder: (context) => SimpleDialog(
                    title: Text(l10n.distanceUnits),
                    children: [
                      for (final entry in units.entries)
                        ListTile(
                          title: Text(entry.value),
                          selected: entry.key == prefs.distanceUnit,
                          onTap: () => Navigator.pop(context, entry.key),
                        ),
                    ],
                  ),
                );
                if (unit != null) set(prefs.copyWith(distanceUnit: unit));
              },
            ),
          ],
        ),
      ],
    );
  }

  /// The microphones the phone has now: a headset shows once plugged in.
  Future<void> _chooseMicrophone(
    BuildContext context,
    Preferences prefs,
    ValueChanged<Preferences> set,
  ) async {
    final l10n = AppLocalizations.of(context);
    var found = const <(String, String)>[];
    final recorder = VoiceRecorder();
    try {
      found = await recorder.microphones();
    } on Exception {
      // Only the phone's choice is then offered.
    } finally {
      await recorder.dispose();
    }
    if (!context.mounted) return;
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.microphone),
        children: [
          for (final (id, label) in [('', l10n.microphoneAuto), ...found])
            ListTile(
              title: Text(label),
              selected: id == prefs.microphone,
              onTap: () => Navigator.pop(context, id),
            ),
        ],
      ),
    );
    if (chosen != null) set(prefs.copyWith(microphone: chosen));
  }
}

/// A wheel of the actions, beside what sliding then looks like.
class _SwipePicker extends StatefulWidget {
  const _SwipePicker({required this.prefs, required this.set});

  final Preferences prefs;
  final ValueChanged<Preferences> set;

  @override
  State<_SwipePicker> createState() => _SwipePickerState();
}

class _SwipePickerState extends State<_SwipePicker> {
  late final _wheel = FixedExtentScrollController(
    initialItem: widget.prefs.swipeAction.index,
  );

  @override
  void didUpdateWidget(_SwipePicker old) {
    super.didUpdateWidget(old);
    // The saved choice may arrive after the screen.
    final at = widget.prefs.swipeAction.index;
    if (old.prefs.swipeAction.index != at &&
        _wheel.hasClients &&
        _wheel.selectedItem != at) {
      _wheel.jumpToItem(at);
    }
  }

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = widget.prefs.swipeAction;
    final (icon, _, colour) = swipeLook(context, chosen);
    Widget line(double width) => Container(
      width: width,
      height: 8,
      decoration: BoxDecoration(
        color: scheme.outlineVariant,
        borderRadius: BorderRadius.circular(4),
      ),
    );
    final line2 = BorderSide(color: scheme.primary, width: 2);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      child: Row(
        spacing: 20,
        children: [
          // A conversation slid, and what comes out from under it.
          Expanded(
            child: ExcludeSemantics(
              child: Container(
                height: 76,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      // Shrunk on a narrow phone.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          spacing: 8,
                          children: [
                            const SizedBox(width: 2),
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: scheme.outlineVariant,
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 6,
                              children: [line(26), line(44)],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: ColoredBox(
                        color: colour,
                        child: SizedBox.expand(
                          child: Icon(icon, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 118,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  IgnorePointer(
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        border: Border(top: line2, bottom: line2),
                      ),
                    ),
                  ),
                  ListWheelScrollView(
                    controller: _wheel,
                    itemExtent: 40,
                    physics: const FixedExtentScrollPhysics(),
                    overAndUnderCenterOpacity: 0.4,
                    onSelectedItemChanged: (index) => widget.set(
                      widget.prefs.copyWith(
                        swipeAction: SwipeAction.values[index],
                      ),
                    ),
                    children: [
                      for (final action in SwipeAction.values)
                        Semantics(
                          button: true,
                          selected: action == chosen,
                          child: InkWell(
                            onTap: () => _wheel.animateToItem(
                              action.index,
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOut,
                            ),
                            child: Center(
                              child: Text(
                                swipeLook(context, action).$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
