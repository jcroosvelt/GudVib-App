import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../demo/demo_data.dart';

/// Photo of a demo character, or initials on a colour derived from the name.
class Avatar extends StatelessWidget {
  const Avatar(
    this.name, {
    super.key,
    this.radius = 28,
    this.group = false,
    this.online = false,
    this.ring = false,
    this.photo = true,
    this.image,
  });

  /// Picture kept on this device, shown instead of anything else.
  final Uint8List? image;

  final String name;
  final double radius;
  final bool group;
  final bool online;

  /// Coloured ring: an unseen status.
  final bool ring;

  /// False forces the icon or initials.
  final bool photo;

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
    // A handle is written with its @, which is not a letter of it.
    final words = name
        .replaceAll('@', ' ')
        .trim()
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    final initials = words.take(2).map((w) => w.characters.first).join();
    final ImageProvider<Object>? asset = image != null
        ? MemoryImage(image!)
        : switch (photo ? Demo.photo(name) : null) {
            final path? => AssetImage(path),
            null => null,
          };
    Widget avatar = CircleAvatar(
      radius: radius,
      backgroundColor: group
          ? _colors.first
          : _colors[name.codeUnits.fold(0, (a, b) => a + b) % _colors.length],
      foregroundColor: Colors.white,
      backgroundImage: asset,
      child: asset != null
          ? null
          : group
          ? Icon(Icons.groups, size: radius * 1.1)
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
        padding: const EdgeInsets.all(2.5),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [Color(0xFFFF9A2E), Color(0xFF0B45E6)],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.surface,
          ),
          child: avatar,
        ),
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
                border: Border.all(
                  color: Theme.of(context).colorScheme.surface,
                  width: 2,
                ),
              ),
            ),
          ),
        ],
      );
    }
    return ExcludeSemantics(child: avatar);
  }
}
