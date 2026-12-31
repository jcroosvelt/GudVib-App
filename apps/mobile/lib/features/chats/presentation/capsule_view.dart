// The time capsule in the conversation, and the screen that seals one.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/card_art.dart';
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

String _until(AppLocalizations l10n, Duration left) {
  // The minute under way counts: never "0 min" before it opens.
  final minutes = (left.inSeconds / 60).ceil();
  if (minutes >= 1440) {
    return l10n.capsuleDays(minutes ~/ 1440, minutes % 1440 ~/ 60);
  }
  if (minutes >= 60) return l10n.capsuleHours(minutes ~/ 60, minutes % 60);
  return l10n.capsuleMinutes(minutes);
}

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final capsule = widget.capsule;
    const soft = TextStyle(color: Color(0xD9FFFFFF), fontSize: 12.5);
    final waiting = !capsule.gone && !capsule.opened;
    return SizedBox(
      width: 268,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardArt(
            CardScene.capsule,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    l10n.capsuleTitle,
                    style: soft.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (capsule.gone)
                    Text(l10n.capsuleGone, style: soft)
                  else if (capsule.opened)
                    const Icon(
                      Icons.hourglass_bottom,
                      color: Color(0xFFFFD98A),
                      size: 30,
                    )
                  else ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 46),
                      child: Text(
                        capsule.due
                            ? l10n.capsuleReady
                            : l10n.capsuleLocked(
                                _date(context, capsule.at),
                                _time(context, capsule.at),
                              ),
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Row(
                      spacing: 10,
                      children: [
                        _Seal(open: capsule.due),
                        if (!capsule.due)
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x26FFFFFF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                l10n.capsuleLeft(
                                  _until(
                                    l10n,
                                    capsule.at.difference(DateTime.now()),
                                  ),
                                ),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFFFD98A),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (capsule.opened && !capsule.gone) ...[
            const SizedBox(height: 10),
            if (capsule.text.isNotEmpty)
              SelectableText(
                capsule.text,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              l10n.capsuleOpened,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
          if (waiting && widget.enabled && capsule.due)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFFC76B),
                  foregroundColor: const Color(0xFF2A1A00),
                ),
                onPressed: widget.onOpen,
                icon: const Icon(Icons.lock_open),
                label: Text(l10n.capsuleOpen),
              ),
            )
          else if (waiting && widget.enabled && widget.mine)
            TextButton(
              onPressed: widget.onCancel,
              child: Text(
                l10n.capsuleCancel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}

/// The wax seal that keeps it shut.
class _Seal extends StatelessWidget {
  const _Seal({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: Alignment(-0.3, -0.4),
        colors: [Color(0xFFFF8A6B), Color(0xFFC0263B), Color(0xFF7A0F25)],
      ),
      boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 8)],
    ),
    child: Icon(
      open ? Icons.lock_open : Icons.lock_outline,
      color: const Color(0xFFFFE9D6),
      size: 22,
    ),
  );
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
                  const SizedBox(height: 12),
                  CardArt(
                    CardScene.capsule,
                    radius: 22,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        spacing: 14,
                        children: [
                          const _Seal(open: false),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 40),
                              child: Text(
                                l10n.capsuleLeft(
                                  _until(l10n, _at.difference(DateTime.now())),
                                ),
                                style: const TextStyle(
                                  fontSize: 20,
                                  height: 1.3,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFFFD98A),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                  // The usual leaps, one touch each.
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (days, label) in [
                        (1, l10n.capsuleTomorrow),
                        (7, l10n.capsuleInWeek),
                        (30, l10n.capsuleInMonth),
                        (365, l10n.capsuleInYear),
                      ])
                        ActionChip(
                          label: Text(label),
                          onPressed: () => setState(() {
                            final now = DateTime.now();
                            _at = DateTime(
                              now.year,
                              now.month,
                              now.day + days,
                              _at.hour,
                              _at.minute,
                            );
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
