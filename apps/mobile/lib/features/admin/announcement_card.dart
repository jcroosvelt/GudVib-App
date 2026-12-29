import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

const announcementLevels = ['info', 'warning', 'celebration'];

({Color color, IconData icon}) announcementLook(String level) =>
    switch (level) {
      'warning' => (
        color: const Color(0xFFAA4A05),
        icon: Icons.warning_amber_rounded,
      ),
      'celebration' => (
        color: const Color(0xFF5B1FC4),
        icon: Icons.celebration_outlined,
      ),
      _ => (color: BrandColors.royal, icon: Icons.campaign_outlined),
    };

/// A message of the team, as everyone sees it.
class AnnouncementCard extends StatelessWidget {
  const AnnouncementCard({
    super.key,
    required this.title,
    required this.text,
    required this.level,
    this.trailing,
    this.brief = false,
  });

  /// Two lines at most: a touch shows the whole message.
  final bool brief;

  final String title;
  final String text;
  final String level;
  final Widget? trailing;

  Future<void> _read(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(announcementLook(level).icon),
      title: Text(title),
      content: SingleChildScrollView(child: Text(text)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final look = announcementLook(level);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [look.color, Color.lerp(look.color, Colors.black, 0.3)!],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          textColor: Colors.white,
          iconColor: Colors.white,
          leading: Icon(look.icon, size: 30),
          title: Text(
            title,
            maxLines: brief ? 1 : null,
            overflow: brief ? TextOverflow.ellipsis : null,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            text,
            maxLines: brief ? 2 : null,
            overflow: brief ? TextOverflow.ellipsis : null,
          ),
          onTap: brief ? () => _read(context) : null,
          trailing: trailing,
        ),
      ),
    );
  }
}
