import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../demo/demo_data.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../chats_controller.dart';
import '../data/messaging.dart';
import 'conversation_parts.dart';
import 'encryption_notice.dart';

/// A real, end-to-end encrypted conversation.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _input = TextEditingController();
  var _sending = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    void explain(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    setState(() => _sending = true);
    try {
      await ref.read(chatsProvider.notifier).send(widget.chatId, text);
      // Kept in the field until it has left, so that nothing is lost.
      if (mounted) _input.clear();
    } on ChatFailure catch (error) {
      explain(switch (error.problem) {
        ChatProblem.peerNotReady => l10n.peerNotReady,
        ChatProblem.waitingToBeAdded => l10n.waitingToBeAdded,
      });
    } on AuthFailure catch (error) {
      explain(failureMessage(l10n, error.reason));
    } on Exception {
      explain(l10n.messageNotSent);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _showSafetyNumber() async {
    final l10n = AppLocalizations.of(context);
    final number = await ref
        .read(chatsProvider)
        .messaging
        ?.safetyNumber(widget.chatId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.safetyNumber),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (number != null) ...[
              SelectableText(
                [
                  for (var i = 0; i < number.length; i += 5)
                    number.substring(i, i + 5),
                ].join('  '),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, height: 1.8),
              ),
              const SizedBox(height: Spacing.m),
            ],
            Text(
              number == null ? l10n.safetyNumberLater : l10n.safetyNumberHelp,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final chat = ref.watch(chatsProvider).byId(widget.chatId);
    if (chat == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (chat.unread > 0) {
      Future.microtask(
        () => ref.read(chatsProvider.notifier).markRead(chat.id),
      );
    }
    final dates = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        titleSpacing: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Avatar(chat.displayName, radius: 22, photo: false),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '@${chat.username}',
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
          IconButton(
            tooltip: l10n.safetyNumber,
            color: scheme.primary,
            icon: const Icon(Icons.lock_outline),
            onPressed: _showSafetyNumber,
          ),
          const SizedBox(width: Spacing.s),
        ],
      ),
      body: CustomPaint(
        painter: Doodles(scheme.onSurface.withValues(alpha: 0.05)),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(14),
                  // The notice sits above the oldest message.
                  itemCount: chat.messages.length + 1,
                  itemBuilder: (context, index) {
                    if (index == chat.messages.length) {
                      return EncryptionNotice(chat.displayName);
                    }
                    final message =
                        chat.messages[chat.messages.length - 1 - index];
                    return Bubble(
                      DemoMessage(
                        message.text,
                        dates.formatTimeOfDay(
                          TimeOfDay.fromDateTime(message.sentAt),
                        ),
                        mine: message.mine,
                      ),
                      received: false,
                    );
                  },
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
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: TextField(
                            controller: _input,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 4000,
                            decoration: InputDecoration(
                              hintText: l10n.writeMessage,
                              border: InputBorder.none,
                              counterText: '',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.s),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        fixedSize: const Size(52, 52),
                      ),
                      tooltip: l10n.send,
                      icon: const Icon(Icons.send),
                      onPressed: _sending ? null : _send,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
