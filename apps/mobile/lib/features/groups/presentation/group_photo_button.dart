import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/avatar.dart';

/// The picture of a group, with a camera on it when it may be changed.
class GroupPhotoButton extends StatelessWidget {
  const GroupPhotoButton({
    required this.name,
    required this.image,
    required this.label,
    required this.onTap,
    super.key,
  });

  final String name;
  final Uint8List? image;
  final String label;

  /// Null when this account may not change the picture.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final avatar = Avatar(
      name,
      radius: 52,
      group: true,
      photo: false,
      image: image,
    );
    if (onTap == null) return Center(child: avatar);
    return Center(
      child: Tooltip(
        message: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Stack(
            children: [
              avatar,
              Positioned(
                right: 0,
                bottom: 0,
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.surface,
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: scheme.primary,
                    child: Icon(
                      Icons.photo_camera,
                      size: 18,
                      color: scheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
