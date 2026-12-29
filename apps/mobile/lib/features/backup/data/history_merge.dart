import '../../chats/data/chat_models.dart';

/// What goes into a backup: every conversation, without the messages that are
/// meant to disappear.
List<Map<String, Object?>> historyForBackup(Iterable<Conversation> chats) => [
  for (final chat in chats)
    chat.toJson()
      ..['messages'] = [
        for (final message in chat.messages)
          // What has not left stays on the device that will send it.
          if (message.expiresAt == null && !message.waiting) message.toJson(),
      ],
];

/// Adds to [local] what only [restored] has. What this device already knows
/// wins, except that a message deleted for everyone stays deleted. Returns how
/// many messages came back.
int mergeHistory(Map<String, Conversation> local, List<Object?> restored) {
  var added = 0;
  for (final item in restored) {
    final old = Conversation.fromJson(item! as Map<String, Object?>);
    final chat = local[old.id];
    if (chat == null) {
      old.unread = 0;
      local[old.id] = old;
      added += old.messages.length;
      continue;
    }
    final known = {for (final message in chat.messages) message.id: message};
    for (final message in old.messages) {
      final mine = known[message.id];
      if (mine == null) {
        chat.messages.add(message);
        added++;
      } else if (message.deleted && !mine.deleted) {
        chat.messages[chat.messages.indexOf(mine)] = message;
      }
    }
    chat.messages.sort((a, b) => a.sentAt.compareTo(b.sentAt));
    // What this device chose is kept; what it never chose comes back.
    chat
      ..pinned = chat.pinned || old.pinned
      ..favorite = chat.favorite || old.favorite
      ..locked = chat.locked || old.locked
      ..contact = chat.contact || old.contact
      ..theme = chat.theme == 0 ? old.theme : chat.theme;
  }
  return added;
}
