import 'package:material_ui/material_ui.dart';

/// The GudVib pattern, black in dark mode and white in light mode.
class Wallpaper extends StatelessWidget {
  const Wallpaper({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF121214) : Colors.white,
        image: DecorationImage(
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
      ),
      child: child,
    );
  }
}
