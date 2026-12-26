import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';

/// A conversation in demo mode. Typed messages stay in memory and are lost
/// when the screen closes.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.chat});

  final DemoChat chat;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messages = [...Demo.messages];
  final _input = TextEditingController();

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
    final chat = widget.chat;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: theme.colorScheme.surface,
        title: Row(
          children: [
            Avatar(chat.name, radius: 20, group: chat.group),
            const SizedBox(width: Spacing.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat.name,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    chat.group
                        ? l10n.memberCount(chat.members)
                        : chat.online
                        ? l10n.online
                        : '',
                    style: theme.textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.videoCall,
            color: theme.colorScheme.primary,
            icon: const Icon(Icons.videocam),
            onPressed: () => comingSoon(context),
          ),
          IconButton(
            tooltip: l10n.audioCall,
            color: theme.colorScheme.primary,
            icon: const Icon(Icons.call),
            onPressed: () => comingSoon(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const DemoBanner(),
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(Spacing.m),
                itemCount: _messages.length,
                itemBuilder: (context, index) =>
                    _Bubble(_messages[_messages.length - 1 - index]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Spacing.s),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: l10n.writeMessage,
                        filled: true,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderSide: BorderSide.none,
                          borderRadius: BorderRadius.circular(Spacing.l),
                        ),
                        suffixIcon: IconButton(
                          tooltip: l10n.attach,
                          icon: const Icon(Icons.attach_file),
                          onPressed: () => comingSoon(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: Spacing.s),
                  IconButton.filled(
                    tooltip: l10n.send,
                    icon: const Icon(Icons.send),
                    onPressed: _send,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);

  final DemoMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = message.mine;
    final background = mine ? scheme.primary : scheme.surfaceContainerHigh;
    final foreground = mine ? scheme.onPrimary : scheme.onSurface;
    final content = switch (message.kind) {
      MessageKind.text => Text(
        message.text,
        style: TextStyle(color: foreground, fontSize: 15),
      ),
      MessageKind.photo => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 220,
          height: 130,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF3FA9F5), Color(0xFF27C3C9), Color(0xFFF2D9A6)],
            ),
          ),
          child: const Icon(Icons.beach_access, color: Colors.white, size: 48),
        ),
      ),
      MessageKind.voice => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.play_circle_fill, color: foreground, size: 32),
          const SizedBox(width: Spacing.s),
          for (final h in const [8, 16, 12, 22, 14, 24, 10, 18, 12, 20, 8, 14])
            Container(
              width: 3,
              height: h.toDouble(),
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              color: foreground.withValues(alpha: 0.8),
            ),
          const SizedBox(width: Spacing.s),
          Text(message.text, style: TextStyle(color: foreground)),
        ],
      ),
    };

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 290),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            content,
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.time,
                  style: TextStyle(color: foreground, fontSize: 10),
                ),
                if (mine) ...[
                  const SizedBox(width: 3),
                  Icon(Icons.done_all, size: 14, color: foreground),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
