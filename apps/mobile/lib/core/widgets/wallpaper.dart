import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/preferences.dart';
import '../../features/settings/wallpaper_photo.dart';

/// Behind the messages: the GudVib pattern, black or white, or a photo from
/// the gallery.
class Wallpaper extends ConsumerWidget {
  const Wallpaper({required this.child, this.chat, super.key});

  final Widget child;

  /// The conversation shown. Elsewhere the pattern just follows the mode.
  final String? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var choice = '';
    var photoKey = '';
    final chat = this.chat;
    if (chat != null) {
      final prefs = ref.watch(preferencesProvider);
      final own = prefs.chatWallpapers[chat] ?? '';
      choice = own.isEmpty ? prefs.wallpaper : own;
      photoKey = own.isEmpty ? '' : chat;
    }
    final photo = choice.startsWith('photo')
        ? ref.watch(wallpaperPhotoProvider(photoKey)).value
        : null;
    return DecoratedBox(
      decoration: wallpaperDecoration(
        dark: switch (choice) {
          'dark' => true,
          'light' => false,
          // A conversation is white until another background is chosen.
          '' when chat != null => false,
          _ => Theme.of(context).brightness == Brightness.dark,
        },
        photo: photo,
        color: wallpaperColorOf(choice),
      ),
      child: child,
    );
  }
}

/// The plain colours offered: by day, then by night. Chosen as `c0`, `c1`…
const wallpaperColors = [
  (Color(0xFFE3ECFF), Color(0xFF0E1A33)),
  (Color(0xFFEFE5FF), Color(0xFF1D1233)),
  (Color(0xFFFFE5EF), Color(0xFF33101F)),
  (Color(0xFFFFEBD9), Color(0xFF33200F)),
  (Color(0xFFFFF6CC), Color(0xFF2D2808)),
  (Color(0xFFDFF5E6), Color(0xFF0E2A1B)),
  (Color(0xFFDDF4F6), Color(0xFF0B272B)),
  (Color(0xFFECE7E1), Color(0xFF26221E)),
];

/// The colour of a choice like `c3`, or null.
(Color, Color)? wallpaperColorOf(String choice) {
  final index = choice.startsWith('c')
      ? int.tryParse(choice.substring(1))
      : null;
  return index == null || index < 0 || index >= wallpaperColors.length
      ? null
      : wallpaperColors[index];
}

BoxDecoration wallpaperDecoration({
  required bool dark,
  Uint8List? photo,
  (Color, Color)? color,
}) => BoxDecoration(
  color: color != null
      ? (dark ? color.$2 : color.$1)
      : dark
      ? const Color(0xFF121214)
      : Colors.white,
  image: photo != null
      ? DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover)
      : DecorationImage(
          image: const AssetImage('assets/brand/doodles.png'),
          // One white drawing, tinted for each mode.
          colorFilter: ColorFilter.mode(
            color != null
                ? (dark ? Colors.white : Colors.black).withValues(alpha: 0.07)
                : dark
                ? const Color(0xFF2C2C30)
                : const Color(0xFFE7E7EA),
            BlendMode.srcIn,
          ),
          scale: 2,
          // Its own size: by default it would shrink to fit the screen.
          fit: BoxFit.none,
          alignment: Alignment.topCenter,
          repeat: ImageRepeat.repeat,
        ),
);
