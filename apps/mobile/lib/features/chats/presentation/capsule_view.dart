// The time capsule in the conversation, and the screen that seals one.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/brand_scaffold.dart';
import '../../../l10n/app_localizations.dart';
import '../../admin/admin_widgets.dart' show Panel;
import '../../media/data/media_models.dart';
import '../../media/presentation/pick_media.dart';
import '../data/capsule.dart';

String _date(BuildContext context, DateTime at) =>
    MaterialLocalizations.of(context).formatMediumDate(at);

String _time(BuildContext context, DateTime at) =>
    MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(at));

/// Inside a light bubble.
class CapsuleView extends StatefulWidget {
  const CapsuleView(
    this.capsule, {
    super.key,
    required this.mine,
    required this.onOpen,
    required this.onCancel,
    this.enabled = true,
  });

  final Capsule capsule;
  final bool mine;
  final bool enabled;
  final VoidCallback onOpen;
  final VoidCallback onCancel;

  @override
  State<CapsuleView> createState() => _CapsuleViewState();
}

class _CapsuleViewState extends State<CapsuleView> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // The countdown moves, and the button comes when the date does.
    if (!widget.capsule.opened && !widget.capsule.due) {
      _tick = Timer.periodic(const Duration(seconds: 20), (timer) {
        if (widget.capsule.due) timer.cancel();
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _left(AppLocalizations l10n, Duration left) {
    // The minute under way counts: never "0 min" before it opens.
    final minutes = (left.inSeconds / 60).ceil();
    if (minutes >= 1440) {
      return l10n.capsuleDays(minutes ~/ 1440, minutes % 1440 ~/ 60);
    }
    if (minutes >= 60) return l10n.capsuleHours(minutes ~/ 60, minutes % 60);
    return l10n.capsuleMinutes(minutes);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final capsule = widget.capsule;
    final grey = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5);
    const strong = TextStyle(fontWeight: FontWeight.w700);
    return SizedBox(
      width: 260,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.capsuleTitle,
            style: TextStyle(
              color: scheme.primary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (capsule.gone)
            Text(l10n.capsuleGone, style: grey)
          else if (capsule.opened) ...[
            if (capsule.text.isNotEmpty)
              SelectableText(
                capsule.text,
                style: TextStyle(color: scheme.onSurface, fontSize: 15),
              ),
            const SizedBox(height: 4),
            Text(l10n.capsuleOpened, style: grey),
          ] else ...[
            Row(
              spacing: 12,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: scheme.secondaryContainer,
                  foregroundColor: scheme.primary,
                  child: Icon(
                    capsule.due ? Icons.lock_open : Icons.lock_outline,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        capsule.due
                            ? l10n.capsuleReady
                            : l10n.capsuleLocked(
                                _date(context, capsule.at),
                                _time(context, capsule.at),
                              ),
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (!capsule.due)
                        Text(
                          l10n.capsuleLeft(
                            _left(l10n, capsule.at.difference(DateTime.now())),
                          ),
                          style: grey,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.enabled && capsule.due)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: FilledButton(
                  onPressed: widget.onOpen,
                  child: Text(l10n.capsuleOpen),
                ),
              )
            else if (widget.enabled && widget.mine)
              TextButton(
                onPressed: widget.onCancel,
                child: Text(l10n.capsuleCancel, style: strong),
              ),
          ],
        ],
      ),
    );
  }
}

typedef NewCapsule = ({DateTime at, String text, MediaDraft? draft});

/// Writes a capsule and chooses when it opens.
class CapsuleEditor extends StatefulWidget {
  const CapsuleEditor({super.key, this.chatId});

  final String? chatId;

  static Future<NewCapsule?> open(BuildContext context, String chatId) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<NewCapsule>(
          builder: (_) => CapsuleEditor(chatId: chatId),
        ),
      );

  @override
  State<CapsuleEditor> createState() => _CapsuleEditorState();
}

class _CapsuleEditorState extends State<CapsuleEditor> {
  final _text = TextEditingController();
  MediaDraft? _draft;

  /// Tomorrow, on the hour.
  late DateTime _at = () {
    final d = DateTime.now().add(const Duration(days: 1));
    return DateTime(d.year, d.month, d.day, d.hour);
  }();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final media = await composeMedia(context, chatId: widget.chatId);
    if (media == null || !mounted) return;
    setState(() {
      _draft = media.draft;
      if (_text.text.isEmpty) _text.text = media.caption;
    });
  }

  Future<void> _day() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _at.isBefore(now) ? now : _at,
      firstDate: now,
      lastDate: DateTime(now.year + 10, now.month, now.day),
    );
    if (day == null || !mounted) return;
    setState(
      () => _at = DateTime(day.year, day.month, day.day, _at.hour, _at.minute),
    );
  }

  Future<void> _hour() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (time == null || !mounted) return;
    setState(
      () =>
          _at = DateTime(_at.year, _at.month, _at.day, time.hour, time.minute),
    );
  }

  void _seal() {
    final l10n = AppLocalizations.of(context);
    final text = _text.text.trim();
    final error = text.isEmpty && _draft == null
        ? l10n.capsuleEmpty
        : !_at.isAfter(DateTime.now())
        ? l10n.capsuleFuture
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop<NewCapsule>(context, (at: _at, text: text, draft: _draft));
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final draft = _draft;
    return BrandScaffold(
      title: Text(l10n.capsuleTitle),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                children: [
                  _heading(l10n.capsuleMessage),
                  Panel(
                    child: TextField(
                      controller: _text,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 4,
                      maxLines: 10,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(maxCapsuleText),
                      ],
                      decoration: InputDecoration(
                        hintText: l10n.capsuleHint,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.all(16),
                      ),
                    ),
                  ),
                  Panel(
                    child: ListTile(
                      leading: Icon(Icons.attach_file, color: scheme.primary),
                      title: Text(
                        draft == null
                            ? l10n.capsuleFile
                            : draft.name ??
                                  (draft.seconds == null
                                      ? l10n.mediaPhoto
                                      : l10n.mediaVideo),
                        style: const TextStyle(fontSize: 14.5),
                      ),
                      trailing: draft == null
                          ? null
                          : IconButton(
                              tooltip: MaterialLocalizations.of(context)
                                  .deleteButtonTooltip,
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() => _draft = null),
                            ),
                      onTap: _attach,
                    ),
                  ),
                  _heading(l10n.capsuleWhen),
                  Panel(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.event, color: scheme.primary),
                          title: Text(_date(context, _at)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _day,
                        ),
                        Divider(height: 1, color: scheme.outlineVariant),
                        ListTile(
                          leading: Icon(Icons.schedule, color: scheme.primary),
                          title: Text(_time(context, _at)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _hour,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Text(
                  error,
                  style: TextStyle(color: scheme.error, fontSize: 13),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _seal,
                child: Text(l10n.capsuleSeal),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
