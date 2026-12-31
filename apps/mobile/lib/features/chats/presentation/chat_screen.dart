import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/wallpaper.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../l10n/app_localizations.dart';
import '../../preview/preview_screens.dart';
import 'conversation_parts.dart';
import 'emoji_panel.dart';

/// A conversation in demo mode. Typed messages stay in memory and are lost
/// when the screen closes.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chat, this.isNew = false});

  final DemoChat chat;

  /// Opened from the contacts with no earlier message.
  final bool isNew;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final _messages = <DemoMessage>[if (!widget.isNew) ...Demo.messages];
  final _input = TextEditingController();
  var _emoji = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final time = TimeOfDay.now().format(context);
    setState(() => _messages.add(DemoMessage(text, time, mine: true)));
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chat = widget.chat;

    Widget action(IconData icon, String tooltip) => IconButton(
      tooltip: tooltip,
      color: scheme.primary,
      icon: Icon(icon, size: 28),
      onPressed: () => comingSoon(context),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        titleSpacing: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Avatar(chat.name, radius: 22, group: chat.group),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PremiumName(
                    chat.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    chat.group
                        ? l10n.memberCount(chat.members)
                        : chat.online
                        ? l10n.online
                        : '',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          action(Icons.videocam_outlined, l10n.videoCall),
          action(Icons.call_outlined, l10n.audioCall),
          const SizedBox(width: Spacing.s),
        ],
      ),
      body: Wallpaper(
        chat: 'demo',
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(14),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) =>
                      Bubble(_messages[_messages.length - 1 - index]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: scheme.surfaceContainerLowest,
                        elevation: 1,
                        borderRadius: BorderRadius.circular(28),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: l10n.emoji,
                              icon: const Icon(Icons.sentiment_satisfied_alt),
                              onPressed: () {
                                FocusScope.of(context).unfocus();
                                setState(() => _emoji = !_emoji);
                              },
                            ),
                            Expanded(
                              child: TextField(
                                textCapitalization:
                                    TextCapitalization.sentences,
                                controller: _input,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) => _send(),
                                minLines: 1,
                                maxLines: 4,
                                decoration: InputDecoration(
                                  hintText: l10n.writeMessage,
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.attach,
                              icon: const Icon(Icons.attach_file),
                              onPressed: () => showAttachSheet(context),
                            ),
                            IconButton(
                              tooltip: l10n.camera,
                              icon: const Icon(Icons.photo_camera_outlined),
                              onPressed: () => comingSoon(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.s),
                    ValueListenableBuilder(
                      valueListenable: _input,
                      builder: (context, value, _) {
                        final empty = value.text.trim().isEmpty;
                        return IconButton.filled(
                          style: IconButton.styleFrom(
                            fixedSize: const Size(52, 52),
                          ),
                          tooltip: empty ? l10n.voiceMessage : l10n.send,
                          icon: Icon(empty ? Icons.mic : Icons.send),
                          onPressed: empty ? () => comingSoon(context) : _send,
                        );
                      },
                    ),
                  ],
                ),
              ),
              if (_emoji)
                SizedBox(
                  height: 300,
                  child: EmojiPanel(onPick: (emoji) => _input.text += emoji),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
