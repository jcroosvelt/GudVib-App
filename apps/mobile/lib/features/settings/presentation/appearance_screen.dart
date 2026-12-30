import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/theme/name_colors.dart';
import '../../../core/widgets/wallpaper.dart';
import '../../../demo/demo_data.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/failure_message.dart';
import '../../auth/auth_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../chats/presentation/chat_options.dart';
import '../../chats/presentation/conversation_parts.dart';
import '../app_icon.dart';
import '../preferences.dart';
import 'settings_widgets.dart';
import 'wallpaper_picker.dart';

/// Colour themes: a colour for my bubbles and the background that goes with
/// it.
const _themes = [
  (0, ''),
  (0, 'c0'),
  (1, 'c5'),
  (2, 'c1'),
  (3, 'c2'),
  (4, 'c3'),
  (5, 'c7'),
  (0, 'dark'),
];

/// How the application and its conversations look.
class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    void set(Preferences next) =>
        ref.read(preferencesProvider.notifier).change(next);
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final size = (prefs.messageScale * normalText).round().clamp(
      smallestText,
      largestText,
    );
    return SectionPage(
      title: l10n.appearance,
      children: [
        SettingsCard(
          title: l10n.messageSize,
          children: [
            _Slider(
              value: size,
              min: smallestText,
              max: largestText,
              label: l10n.messageSize,
              onChanged: (value) =>
                  set(prefs.copyWith(messageScale: value / normalText)),
            ),
            const _Preview(),
            CardRow(
              l10n.changeWallpaper,
              icon: Icons.wallpaper,
              onTap: () => openSection(context, const WallpaperSection()),
            ),
            const _NameColour(),
          ],
        ),
        SettingsCard(
          title: l10n.colorThemes,
          children: [
            SizedBox(
              height: 122,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                itemCount: _themes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final (colour, paper) = _themes[index];
                  return _ThemeTile(
                    label: l10n.themeNumber(index + 1),
                    mine: chatThemes[colour] ?? accent.main,
                    decoration: wallpaperDecoration(
                      dark: paper == 'dark' || (paper != '' && dark),
                      color: wallpaperColorOf(paper),
                    ),
                    selected:
                        prefs.chatTheme == colour && prefs.wallpaper == paper,
                    onTap: () => set(
                      prefs.copyWith(chatTheme: colour, wallpaper: paper),
                    ),
                  );
                },
              ),
            ),
            CardRow(
              l10n.nightSwitch,
              icon: Icons.dark_mode_outlined,
              on: dark,
              onChanged: (on) => set(
                prefs.copyWith(
                  themeMode: on ? ThemeMode.dark : ThemeMode.light,
                ),
              ),
            ),
            CardRow(
              l10n.autoNight,
              hint: l10n.autoNightHint,
              icon: Icons.brightness_auto_outlined,
              on: prefs.themeMode == ThemeMode.system,
              onChanged: (on) => set(
                prefs.copyWith(
                  themeMode: on
                      ? ThemeMode.system
                      : dark
                      ? ThemeMode.dark
                      : ThemeMode.light,
                ),
              ),
            ),
          ],
        ),
        SettingsCard(
          title: l10n.bubbleCorners,
          children: [
            _Slider(
              value: prefs.bubbleCorners,
              min: 0,
              max: 18,
              label: l10n.bubbleCorners,
              onChanged: (value) => set(prefs.copyWith(bubbleCorners: value)),
            ),
          ],
        ),
        SettingsCard(
          title: l10n.bubbles,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Wrap(
                spacing: 16,
                runSpacing: 18,
                children: [
                  for (var index = 0; index < bubbleStyles; index++)
                    Semantics(
                      button: true,
                      selected: prefs.bubbleStyle == index,
                      label: '${l10n.bubbles} ${index + 1}',
                      child: InkWell(
                        onTap: () => set(prefs.copyWith(bubbleStyle: index)),
                        child: Container(
                          width: 84,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: bubbleDecoration(
                            index,
                            corners: prefs.bubbleCorners.toDouble(),
                            mine: true,
                            fill: chatThemes[prefs.chatTheme] ?? accent.main,
                            edge: scheme.outline,
                          ),
                          child: Icon(
                            prefs.bubbleStyle == index
                                ? Icons.check
                                : Icons.more_horiz,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        SettingsCard(
          title: l10n.messageColor,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final (index, colour) in messageColors.indexed)
                    IconButton(
                      tooltip: '${l10n.messageColor} ${index + 1}',
                      onPressed: () => set(prefs.copyWith(messageColor: index)),
                      icon: CircleAvatar(
                        radius: 15,
                        backgroundColor: colour ?? scheme.onSurface,
                        child: index == prefs.messageColor
                            ? Icon(
                                Icons.check,
                                size: 18,
                                color: colour == null
                                    ? scheme.surface
                                    : Colors.white,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        SettingsCard(
          title: l10n.listView,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(
                spacing: 12,
                children: [
                  for (final (lines, label) in [
                    (2, l10n.twoLines),
                    (3, l10n.threeLines),
                  ])
                    Expanded(
                      child: _LinesChoice(
                        lines: lines,
                        label: label,
                        selected: prefs.listLines == lines,
                        onTap: () => set(prefs.copyWith(listLines: lines)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (canChangeIcon)
          SettingsCard(
            title: l10n.appIcon,
            note: l10n.appIconHint,
            children: [
              SizedBox(
                height: 102,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  children: [
                    for (final (id, icon, colour) in appIcons)
                      Semantics(
                        button: true,
                        selected: prefs.appIcon == id,
                        child: InkWell(
                          onTap: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final done = await setAppIcon(id);
                            if (done) set(prefs.copyWith(appIcon: id));
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  done
                                      ? l10n.appIconChanged
                                      : l10n.appIconFailed,
                                ),
                              ),
                            );
                          },
                          child: SizedBox(
                            width: 78,
                            child: Column(
                              spacing: 4,
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: colour,
                                  child: Icon(
                                    prefs.appIcon == id ? Icons.check : icon,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  appIconName(l10n, id),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        SettingsCard(
          title: l10n.appColor,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final (index, colour) in accents.indexed)
                    Semantics(
                      button: true,
                      selected: prefs.accent == index,
                      label: '${l10n.appColor} ${index + 1}',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => set(prefs.copyWith(accent: index)),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: colour.main,
                          child: prefs.accent == index
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The background of every conversation that has none of its own.
class WallpaperSection extends StatelessWidget {
  const WallpaperSection({super.key});

  @override
  Widget build(BuildContext context) => SectionPage(
    title: AppLocalizations.of(context).wallpaperTitle,
    children: const [WallpaperPicker()],
  );
}

/// A slider with its value written beside it.
class _Slider extends StatelessWidget {
  const _Slider({
    required this.value,
    required this.min,
    required this.max,
    required this.label,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final String label;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 20, 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            label: label,
            child: Slider(
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              value: value.clamp(min, max).toDouble(),
              label: '$value',
              onChanged: (next) {
                if (next.round() != value) onChanged(next.round());
              },
            ),
          ),
        ),
        Text(
          '$value',
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// Two messages, as they would look with the current choices.
class _Preview extends ConsumerWidget {
  const _Preview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(const TimeOfDay(hour: 9, minute: 26));
    Widget bubble(String text, {required bool mine, String? quote}) => Bubble(
      DemoMessage(text, time, mine: mine),
      quote: quote,
      seen: true,
      style: prefs.bubbleStyle,
      corners: prefs.bubbleCorners.toDouble(),
      color: chatThemes.elementAtOrNull(prefs.chatTheme),
      textScale: prefs.messageScale,
      textColor: messageColors.elementAtOrNull(prefs.messageColor),
    );
    return ExcludeSemantics(
      child: IgnorePointer(
        // Behind it, the background of a conversation without its own.
        child: Wallpaper(
          chat: '',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                bubble(
                  l10n.previewQuestion,
                  mine: false,
                  quote: '${l10n.previewName} : ${l10n.previewHello}',
                ),
                bubble(l10n.previewAnswer, mine: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.label,
    required this.mine,
    required this.decoration,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color mine;
  final BoxDecoration decoration;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget pill(Color color, Alignment side) => Align(
      alignment: side,
      child: Container(
        width: 44,
        height: 18,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 76,
          clipBehavior: Clip.antiAlias,
          decoration: decoration.copyWith(
            borderRadius: BorderRadius.circular(14),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              width: selected ? 3 : 1,
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              pill(scheme.surfaceContainerHighest, Alignment.centerLeft),
              pill(mine, Alignment.centerRight),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small drawing of the list with [lines] per conversation.
class _LinesChoice extends StatelessWidget {
  const _LinesChoice({
    required this.lines,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int lines;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget line(double width) => Container(
      width: width,
      height: 5,
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: scheme.outlineVariant,
        borderRadius: BorderRadius.circular(3),
      ),
    );
    final row = Row(
      spacing: 8,
      children: [
        CircleAvatar(radius: 11, backgroundColor: scheme.outlineVariant),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              line(34),
              for (var i = 1; i < lines; i++) line(i == 1 ? 60 : 46),
            ],
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          spacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  width: selected ? 2 : 1,
                  color: selected ? scheme.primary : scheme.outlineVariant,
                ),
              ),
              child: Column(spacing: 10, children: [row, row]),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: selected ? scheme.primary : scheme.outline,
                ),
                Text(label, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The colour of one's name in groups, shown on the name itself.
class _NameColour extends ConsumerWidget {
  const _NameColour();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final account = switch (ref.watch(authProvider)) {
      SignedIn(:final account) => account,
      _ => null,
    };
    if (account == null) return const SizedBox.shrink();
    final colour = nameColor(context, account.nameColor);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      horizontalTitleGap: 18,
      leading: const Icon(Icons.palette_outlined, size: 25),
      title: Text(
        l10n.nameColour,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 120),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: colour.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            account.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colour, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      onTap: () => _choose(context, ref, account),
    );
  }

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    Account account,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final chosen = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.nameColour),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(l10n.nameColourHint),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0; i < nameColorCount; i++)
                  Semantics(
                    button: true,
                    selected: i == account.nameColor,
                    label: l10n.colourNumber(i + 1),
                    child: InkResponse(
                      onTap: () => Navigator.pop(context, i),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: nameColor(context, i),
                        child: i == account.nameColor
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (chosen == null || chosen == account.nameColor) return;
    try {
      await ref.read(authProvider.notifier).setNameColor(chosen);
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }
}
