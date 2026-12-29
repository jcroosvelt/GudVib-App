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
          _ => Theme.of(context).brightness == Brightness.dark,
        },
        photo: photo,
      ),
      child: child,
    );
  }
}

BoxDecoration wallpaperDecoration({required bool dark, Uint8List? photo}) =>
    BoxDecoration(
      color: dark ? const Color(0xFF121214) : Colors.white,
      image: photo != null
          ? DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover)
          : DecorationImage(
              image: const AssetImage('assets/brand/doodles.png'),
              // One white drawing, tinted for each mode.
              colorFilter: ColorFilter.mode(
                dark ? const Color(0xFF2C2C30) : const Color(0xFFE7E7EA),
                BlendMode.srcIn,
              ),
              scale: 2,
              // Its own size: by default it would shrink to fit the screen.
              fit: BoxFit.none,
              alignment: Alignment.topCenter,
              repeat: ImageRepeat.repeat,
            ),
    );
