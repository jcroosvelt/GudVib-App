import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/avatar.dart';
import '../../account/avatars.dart';
import '../data/chat_models.dart';

/// The picture of a conversation in a list: the group's, or the person's.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar(this.chat, {this.radius = 28, super.key});

  final Conversation chat;
  final double radius;

  @override
  Widget build(BuildContext context) => chat.isGroup
      ? Avatar(
          chat.displayName,
          radius: radius,
          photo: false,
          group: true,
          image: chat.photoBytes,
        )
      : PersonAvatar(chat.username, chat.displayName, radius: radius);
}
