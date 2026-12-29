import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/wallpaper.dart';
import '../../../l10n/app_localizations.dart';
import '../preferences.dart';
import '../wallpaper_photo.dart';

/// The backgrounds side by side: for one conversation, or for all of them
/// when [chat] is empty.
class WallpaperPicker extends ConsumerWidget {
  const WallpaperPicker({this.chat = '', super.key});

  final String chat;

  Future<void> _choose(BuildContext context, WidgetRef ref, String next) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var value = next;
    if (next == 'photo') {
      final blobs = ref.read(wallpaperBlobsProvider);
      try {
        final bytes = await ref.read(pickWallpaperProvider)(context);
        if (bytes == null) return;
        await blobs.put(wallpaperBlob(chat), bytes);
      } on Exception {
        messenger.showSnackBar(SnackBar(content: Text(l10n.photoFailed)));
        return;
      }
      if (!context.mounted) return;
      ref.invalidate(wallpaperPhotoProvider(chat));
      // A new value each time, so that the screens behind redraw.
      value = 'photo';
    }
    final prefs = ref.read(preferencesProvider);
    await ref
        .read(preferencesProvider.notifier)
        .change(
          chat.isEmpty
              ? prefs.copyWith(wallpaper: value)
              : prefs.copyWith(
                  chatWallpapers: {...prefs.chatWallpapers, chat: value},
                ),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final prefs = ref.watch(preferencesProvider);
    final chosen = chat.isEmpty
        // « Light » was once a choice of its own: it is now the default.
        ? (prefs.wallpaper == 'light' ? '' : prefs.wallpaper)
        : prefs.chatWallpapers[chat] ?? '';
    final photo = ref.watch(wallpaperPhotoProvider(chat)).value;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tiles = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
      child: Row(
        spacing: 8,
        children: [
          for (final (value, label) in [
            if (chat.isEmpty) ...[
              ('', l10n.wallpaperLight),
              ('dark', l10n.wallpaperDark),
              ('auto', l10n.wallpaperAuto),
            ] else ...[
              ('', l10n.wallpaperDefault),
              ('light', l10n.wallpaperLight),
              ('dark', l10n.wallpaperDark),
            ],
            ('photo', l10n.wallpaperPhoto),
          ])
            Expanded(
              child: Semantics(
                button: true,
                selected: chosen == value,
                label: label,
                excludeSemantics: true,
                child: InkWell(
                  onTap: () => _choose(context, ref, value),
                  child: Column(
                    spacing: 4,
                    children: [
                      Container(
                        height: 110,
                        decoration: wallpaperDecoration(
                          // « General » looks like the choice for all.
                          dark: switch (value.isEmpty && chat.isNotEmpty
                              ? prefs.wallpaper
                              : value) {
                            'dark' => true,
                            'auto' || 'photo' => dark,
                            _ => false,
                          },
                          photo: value == 'photo' ? photo : null,
                        ),
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            width: chosen == value ? 3 : 1,
                            color: chosen == value
                                ? scheme.primary
                                : scheme.outlineVariant,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: value == 'photo' && photo == null
                            ? Icon(
                                Icons.add_photo_alternate_outlined,
                                color: scheme.primary,
                              )
                            : null,
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tiles,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Wrap(
            children: [
              for (final (index, (day, night)) in wallpaperColors.indexed)
                IconButton(
                  tooltip: '${l10n.color} ${index + 1}',
                  isSelected: chosen == 'c$index',
                  onPressed: () => _choose(context, ref, 'c$index'),
                  icon: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dark ? night : day,
                      border: Border.all(
                        width: chosen == 'c$index' ? 3 : 1,
                        color: chosen == 'c$index'
                            ? scheme.primary
                            : scheme.outlineVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
