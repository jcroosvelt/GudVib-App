import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/chat_models.dart';

/// Colours of my messages: the brand blue (null) and a few others, all dark
/// enough for white text.
const chatThemes = <Color?>[
  null,
  Color(0xFF00695C),
  Color(0xFF6A1B9A),
  Color(0xFFAD1457),
  Color(0xFFBF360C),
  Color(0xFF263238),
];

/// Choices for disappearing messages, in seconds.
const chatTimers = [0, 86400, 604800, 7776000];

String timerLabel(AppLocalizations l10n, int seconds) => switch (seconds) {
  0 => l10n.timerOff,
  86400 => l10n.timerDay,
  604800 => l10n.timerWeek,
  _ => l10n.timerQuarter,
};

const emojis =
    '😀 😃 😄 😁 😆 😅 🤣 😂 🙂 😉 😊 😇 🥰 😍 🤩 😘 😋 😜 🤪 🤗 🤭 🤔 '
    '🤫 😐 😏 😒 🙄 😬 😌 😴 😷 🤒 🥵 🥶 🥳 😎 🤓 😕 😮 😲 🥺 😢 😭 😱 '
    '😤 😡 🤯 😳 👍 👎 👌 ✌️ 🤞 🤝 👏 🙌 🙏 💪 👋 🤙 ❤️ 🧡 💛 💚 💙 💜 '
    '🖤 💔 💯 🔥 ✨ 🎉 🎂 🎁 ⭐ ☀️ 🌙 🌧️ ⚽ 🎵 📷 📞 ✅ ❌ ❓ ❗';

Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String action,
) async {
  final l10n = AppLocalizations.of(context);
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return answer == true;
}

/// The conversation as plain text, one message per line.
String transcript(BuildContext context, Conversation chat) {
  final l10n = AppLocalizations.of(context);
  final dates = MaterialLocalizations.of(context);
  return [
    for (final message in chat.messages.where((m) => !m.deleted))
      '[${dates.formatCompactDate(message.sentAt)} '
          '${dates.formatTimeOfDay(TimeOfDay.fromDateTime(message.sentAt))}] '
          '${message.mine ? l10n.me : chat.authorOf(message)}: ${message.text}',
  ].join('\n');
}

/// Copies the conversation, after saying that the copy is not protected.
Future<void> exportChat(BuildContext context, Conversation chat) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final text = transcript(context, chat);
  if (!await confirm(context, l10n.exportChat, l10n.exportWarning, l10n.copy)) {
    return;
  }
  await Clipboard.setData(ClipboardData(text: text));
  messenger.showSnackBar(SnackBar(content: Text(l10n.copied)));
}
