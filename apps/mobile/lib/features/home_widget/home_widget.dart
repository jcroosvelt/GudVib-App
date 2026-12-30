import '../../l10n/app_localizations.dart';
import '../chats/data/chat_models.dart';

/// Icons under which the application passes for another one.
const disguisedIcons = ['Notes', 'Calc', 'Weather'];

/// What the widget of the home screen shows. Names and counts only, never the
/// text of a message; nothing of a locked or archived conversation.
Map<String, Object?> homeWidgetContent({
  required AppLocalizations l10n,
  required bool signedIn,
  required bool hasCode,
  required String appIcon,
  required Iterable<Conversation> conversations,
}) {
  // Under a disguised icon, nothing says what this is.
  if (disguisedIcons.contains(appIcon)) {
    return {'title': '', 'note': l10n.widgetOpen};
  }
  if (!signedIn) return {'title': 'GudVib', 'note': l10n.widgetOpen};
  final actions = {
    'message': l10n.widgetMessage,
    'status': l10n.widgetStatus,
    'call': l10n.widgetCall,
  };
  if (hasCode) {
    return {'title': 'GudVib', 'note': l10n.widgetHidden, 'actions': actions};
  }
  final shown = [
    for (final chat in conversations)
      if (!chat.locked &&
          !chat.archived &&
          !chat.left &&
          chat.messages.isNotEmpty &&
          chat.displayName.isNotEmpty)
        chat,
  ]..sort((a, b) => b.messages.last.sentAt.compareTo(a.messages.last.sentAt));
  return {
    'title': 'GudVib',
    'note': l10n.widgetEmpty,
    'actions': actions,
    'chats': [
      for (final chat in shown.take(6))
        {'id': chat.id, 'name': chat.displayName, 'unread': chat.unread},
    ],
  };
}
