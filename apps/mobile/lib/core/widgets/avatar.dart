import 'package:material_ui/material_ui.dart';

/// Initials on a colour derived from the name, until accounts have photos.
class Avatar extends StatelessWidget {
  const Avatar(
    this.name, {
    super.key,
    this.radius = 26,
    this.group = false,
    this.online = false,
    this.ring = false,
  });

  final String name;
  final double radius;
  final bool group;
  final bool online;

  /// Coloured ring: an unseen status.
  final bool ring;

  static const _colors = [
    Color(0xFF0B45E6),
    Color(0xFF8E3B9E),
    Color(0xFF00766C),
    Color(0xFFB4461B),
    Color(0xFF3F51B5),
    Color(0xFF9C2750),
  ];

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(' ').where((w) => w.isNotEmpty).toList();
    final initials = words.take(2).map((w) => w.characters.first).join();
    final color =
        _colors[name.codeUnits.fold(0, (a, b) => a + b) % _colors.length];
    Widget avatar = CircleAvatar(
      radius: radius,
      backgroundColor: color,
      foregroundColor: Colors.white,
      child: group
          ? Icon(Icons.groups, size: radius)
          : Text(
              initials.toUpperCase(),
              style: TextStyle(
                fontSize: radius * 0.7,
                fontWeight: FontWeight.w700,
              ),
              textScaler: TextScaler.noScaling,
            ),
    );
    if (ring) {
      avatar = Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.primary,
            width: 2,
          ),
        ),
        child: avatar,
      );
    }
    if (online) {
      avatar = Stack(
        children: [
          avatar,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: radius * 0.5,
              height: radius * 0.5,
              decoration: BoxDecoration(
                color: const Color(0xFF21B45A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        ],
      );
    }
    return ExcludeSemantics(child: avatar);
  }
}
