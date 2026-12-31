// The card of a poll or a list of tasks, and the screen that writes one.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/living_card.dart';

/// Inside a bubble, written in [color].
class LivingCardView extends StatelessWidget {
  const LivingCardView(
    this.card, {
    super.key,
    required this.color,
    required this.nameOf,
    required this.onVote,
    required this.onTick,
    required this.onClose,
    this.enabled = true,
    this.canClose = false,
  });

  final LivingCard card;
  final Color color;
  final bool enabled;
  final bool canClose;
  final String Function(String id) nameOf;
  final void Function(List<int> choices) onVote;
  final void Function(int item, bool done) onTick;
  final VoidCallback onClose;

  String _who(AppLocalizations l10n, String id) =>
      id == myself ? l10n.cardYou : nameOf(id);

  void _choose(int item) {
    final mine = [...?card.votes[myself]];
    if (mine.remove(item)) return onVote(mine);
    onVote(card.multiple ? [...mine, item] : [item]);
  }

  void _history(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    String line(CardEvent e) {
      final who = _who(l10n, e.by);
      final what = [
        for (final i in e.items)
          if (i < card.items.length) '« ${card.items[i]} »',
      ].join(', ');
      return switch (e.what) {
        'vote' => l10n.cardVoted(who, what),
        'unvote' => l10n.cardUnvoted(who),
        'done' => l10n.cardTicked(who, what),
        'undone' => l10n.cardUnticked(who, what),
        _ => l10n.cardShut(who),
      };
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (card.history.isEmpty) ListTile(title: Text(l10n.cardNoHistory)),
            for (final e in card.history.reversed)
              ListTile(
                dense: true,
                title: Text(line(e)),
                subtitle: Text(
                  '${dates.formatShortDate(e.at)} · '
                  '${dates.formatTimeOfDay(TimeOfDay.fromDateTime(e.at))}',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, AppLocalizations l10n, int i) {
    final faint = color.withValues(alpha: 0.75);
    final chosen = card.tasks
        ? card.done.containsKey(i)
        : card.votes[myself]?.contains(i) ?? false;
    final open = enabled && !card.closed;
    final count = card.tasks ? 0 : card.countOf(i);
    return Semantics(
      checked: chosen,
      child: InkWell(
        onTap: !open
            ? null
            : card.tasks
            ? () => onTick(i, !chosen)
            : () => _choose(i),
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            spacing: 8,
            children: [
              Icon(
                card.tasks || card.multiple
                    ? (chosen ? Icons.check_box : Icons.check_box_outline_blank)
                    : (chosen
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked),
                size: 22,
                color: color,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 3,
                    children: [
                      Text(
                        card.items[i],
                        style: TextStyle(
                          color: color,
                          decoration: card.tasks && chosen
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: color,
                        ),
                      ),
                      if (card.done[i] case final by?)
                        Text(
                          _who(l10n, by),
                          style: TextStyle(color: faint, fontSize: 11),
                        ),
                      if (!card.tasks)
                        LinearProgressIndicator(
                          value: card.votes.isEmpty
                              ? 0
                              : count / card.votes.length,
                          minHeight: 4,
                          color: color,
                          backgroundColor: color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                    ],
                  ),
                ),
              ),
              if (!card.tasks)
                Text(
                  '$count',
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final faint = color.withValues(alpha: 0.75);
    final kind = card.tasks
        ? l10n.cardDone(card.done.length, card.items.length)
        : card.multiple
        ? l10n.cardSeveral
        : l10n.cardOneAnswer;
    final button = TextButton.styleFrom(
      foregroundColor: color,
      padding: const EdgeInsets.symmetric(horizontal: 6),
    );
    return SizedBox(
      width: 250,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            card.title,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            card.closed ? '$kind · ${l10n.cardClosed}' : kind,
            style: TextStyle(color: faint, fontSize: 12),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < card.items.length; i++) _row(context, l10n, i),
          if (!card.tasks)
            Text(
              l10n.cardVoters(card.votes.length),
              style: TextStyle(color: faint, fontSize: 12),
            ),
          Wrap(
            children: [
              TextButton(
                style: button,
                onPressed: () => _history(context),
                child: Text(l10n.cardHistory),
              ),
              if (canClose && enabled && !card.closed)
                TextButton(
                  style: button,
                  onPressed: onClose,
                  child: Text(l10n.cardClose),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Writes a poll or a list of tasks.
class CardEditor extends StatefulWidget {
  const CardEditor({super.key});

  static Future<LivingCard?> open(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<LivingCard>(builder: (_) => const CardEditor()));

  @override
  State<CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<CardEditor> {
  final _title = TextEditingController();
  final _items = [TextEditingController(), TextEditingController()];
  var _tasks = false;
  var _multiple = false;

  @override
  void dispose() {
    _title.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _send() {
    final l10n = AppLocalizations.of(context);
    final card = LivingCard.create(
      tasks: _tasks,
      title: _title.text,
      items: [for (final item in _items) item.text],
      multiple: _multiple,
    );
    if (card == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_tasks ? l10n.cardNeedsTask : l10n.cardNeeds)),
      );
      return;
    }
    Navigator.pop(context, card);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final most = _tasks ? maxCardTasks : maxCardItems;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cardNew)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(l10n.cardPoll)),
                ButtonSegment(value: true, label: Text(l10n.cardTasks)),
              ],
              selected: {_tasks},
              onSelectionChanged: (s) => setState(() => _tasks = s.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(maxCardTitle)],
              decoration: InputDecoration(
                labelText: _tasks ? l10n.cardListTitle : l10n.cardQuestion,
              ),
            ),
            for (final (i, item) in _items.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: item,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(maxCardItem),
                  ],
                  decoration: InputDecoration(
                    labelText: _tasks
                        ? l10n.cardTask(i + 1)
                        : l10n.cardChoice(i + 1),
                  ),
                ),
              ),
            if (_items.length < most)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _items.add(TextEditingController())),
                  icon: const Icon(Icons.add),
                  label: Text(_tasks ? l10n.cardAddTask : l10n.cardAddChoice),
                ),
              ),
            if (!_tasks)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.cardSeveral),
                value: _multiple,
                onChanged: (on) => setState(() => _multiple = on),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _send, child: Text(l10n.send)),
          ],
        ),
      ),
    );
  }
}
