import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';

/// Where one writes: the same under a conversation and under a broadcast.
class ComposerBar extends StatelessWidget {
  const ComposerBar({
    required this.controller,
    required this.focusNode,
    required this.enterSends,
    required this.sending,
    required this.onEmoji,
    required this.onTapField,
    required this.onAttach,
    required this.onSend,
    required this.onSendLater,
    required this.onRecord,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enterSends;
  final bool sending;
  final VoidCallback onEmoji;
  final VoidCallback onTapField;
  final ValueChanged<String>? onChanged;
  final VoidCallback onAttach;
  final VoidCallback onSend;
  final VoidCallback onSendLater;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Material(
            color: scheme.surfaceContainerLowest,
            elevation: 1,
            borderRadius: BorderRadius.circular(28),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.emoji,
                    icon: const Icon(Icons.emoji_emotions_outlined),
                    onPressed: onEmoji,
                  ),
                  Expanded(
                    child: TextField(
                      textCapitalization: TextCapitalization.sentences,
                      controller: controller,
                      focusNode: focusNode,
                      onTap: onTapField,
                      onChanged: onChanged,
                      textInputAction: enterSends
                          ? TextInputAction.send
                          : TextInputAction.newline,
                      keyboardType: enterSends
                          ? TextInputType.text
                          : TextInputType.multiline,
                      onSubmitted: enterSends ? (_) => onSend() : null,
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
                  IconButton(
                    tooltip: l10n.attach,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    onPressed: sending ? null : onAttach,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: Spacing.s),
        // The microphone until something is written.
        ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) {
            final empty = value.text.trim().isEmpty;
            return IconButton.filled(
              style: IconButton.styleFrom(fixedSize: const Size(52, 52)),
              tooltip: empty ? l10n.voiceMessage : l10n.send,
              icon: Icon(empty ? Icons.mic : Icons.send),
              // Writing is never held up by what is still leaving.
              onPressed: !empty
                  ? onSend
                  : sending
                  ? null
                  : onRecord,
              onLongPress: empty ? null : onSendLater,
            );
          },
        ),
      ],
    );
  }
}

/// While a voice note is being recorded, in the place of the field.
class RecordingBar extends StatelessWidget {
  const RecordingBar({
    required this.seconds,
    required this.sending,
    required this.onCancel,
    required this.onSend,
    required this.onSendLater,
    super.key,
  });

  final int seconds;
  final bool sending;
  final VoidCallback onCancel;
  final VoidCallback onSend;
  final VoidCallback onSendLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final time =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    // A panel of its own, to be read whatever the wallpaper.
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, Colors.black, .35)!,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Row(
            spacing: 10,
            children: [
              const Icon(Icons.mic, color: Colors.white),
              Text(
                '${l10n.recording} $time',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              // Moves with each half second heard.
              Expanded(
                child: SizedBox(
                  height: 30,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: 3,
                    children: [
                      for (var i = 0; i < 18; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 3,
                          height: 6 + ((i * 7 + seconds * 11) % 23).toDouble(),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .75),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                color: Colors.white,
                tooltip: l10n.cancel,
                icon: const Icon(Icons.delete_outline),
                onPressed: onCancel,
              ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  fixedSize: const Size(52, 52),
                  backgroundColor: Colors.white,
                  foregroundColor: scheme.primary,
                ),
                tooltip: l10n.send,
                icon: const Icon(Icons.send),
                onPressed: sending ? null : onSend,
                onLongPress: onSendLater,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The ground of the recording line, to be read whatever the wallpaper.
class ComposerGround extends StatelessWidget {
  const ComposerGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: Spacing.s),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      elevation: 1,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
        child: SizedBox(height: 52, child: child),
      ),
    ),
  );
}
