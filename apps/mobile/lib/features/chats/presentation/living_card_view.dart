// The card of a poll or a list of tasks, and the screen that writes one.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/card_art.dart';
import '../../../l10n/app_localizations.dart';
import '../../admin/admin_widgets.dart' show Panel;
import '../data/living_card.dart';

/// Inside a light bubble.
class LivingCardView extends StatelessWidget {
  const LivingCardView(
    this.card, {
    super.key,
    required this.nameOf,
    required this.onVote,
    required this.onTick,
    required this.onClose,
    this.enabled = true,
    this.canClose = false,
  });

  final LivingCard card;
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

  /// Round, filled once chosen; square when several answers may be.
  Widget _mark(Color color, bool chosen) {
    final square = card.multiple || card.tasks;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: chosen ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(square ? 8 : 12),
        border: Border.all(color: color, width: 2),
      ),
      child: chosen
          ? const Icon(Icons.check, size: 16, color: Colors.white)
          : null,
    );
  }

  /// Who chose it, as small discs that overlap.
  Widget _faces(
    AppLocalizations l10n,
    ColorScheme scheme,
    List<String> ids,
    Color color,
  ) => SizedBox(
    height: 18,
    width: 18.0 + 12 * (ids.length.clamp(1, 4) - 1),
    child: Stack(
      children: [
        for (final (k, id) in ids.take(4).indexed)
          Positioned(
            left: 12.0 * k,
            child: ExcludeSemantics(
              child: Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(color: scheme.surface, width: 1.5),
                ),
                child: Text(
                  _who(l10n, id).characters.take(1).toString().toUpperCase(),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _row(BuildContext context, AppLocalizations l10n, int i) {
    final scheme = Theme.of(context).colorScheme;
    final color = choiceColors[i % choiceColors.length];
    final chosen = card.tasks
        ? card.done.containsKey(i)
        : card.votes[myself]?.contains(i) ?? false;
    final open = enabled && !card.closed;
    final share = card.tasks || card.votes.isEmpty
        ? (card.tasks && chosen ? 1.0 : 0.0)
        : card.countOf(i) / card.votes.length;
    final voters = [
      for (final entry in card.votes.entries)
        if (entry.value.contains(i)) entry.key,
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        checked: chosen,
        child: Material(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: !open
                ? null
                : card.tasks
                ? () => onTick(i, !chosen)
                : () => _choose(i),
            child: Stack(
              children: [
                // The choice fills with its share of the voices.
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: share),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: value,
                      child: ColoredBox(color: color.withValues(alpha: 0.2)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                  child: Row(
                    spacing: 10,
                    children: [
                      _mark(color, chosen),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(
                              card.items[i],
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: card.tasks && chosen
                                    ? scheme.onSurfaceVariant
                                    : scheme.onSurface,
                                decoration: card.tasks && chosen
                                    ? TextDecoration.lineThrough
                                    : null,
                                decorationColor: color,
                                decorationThickness: 2,
                              ),
                            ),
                            if (voters.isNotEmpty && !card.tasks)
                              _faces(l10n, scheme, voters, color),
                            if (card.done[i] case final by?)
                              Text(
                                _who(l10n, by),
                                style: TextStyle(
                                  color: color,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!card.tasks && card.votes.isNotEmpty)
                        Text(
                          '${card.countOf(i)}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final button = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    const strong = TextStyle(fontWeight: FontWeight.w700);
    final kind = card.tasks ? l10n.cardTasks : l10n.cardPoll;
    const soft = TextStyle(color: Color(0xD9FFFFFF), fontSize: 12.5);
    return SizedBox(
      width: 268,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardArt(
            card.tasks ? CardScene.tasks : CardScene.poll,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          card.closed ? '$kind · ${l10n.cardClosed}' : kind,
                          style: soft.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          card.title,
                          style: const TextStyle(
                            fontSize: 19,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          card.tasks
                              ? l10n.cardDone(
                                  card.done.length,
                                  card.items.length,
                                )
                              : '${card.multiple ? l10n.cardSeveral : l10n.cardOneAnswer}'
                                    ' · ${l10n.cardVoters(card.votes.length)}',
                          style: soft,
                        ),
                      ],
                    ),
                  ),
                  if (card.tasks)
                    ProgressRing(
                      card.done.length / card.items.length,
                      child: Text(
                        '${card.done.length}/${card.items.length}',
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (var i = 0; i < card.items.length; i++) _row(context, l10n, i),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              TextButton.icon(
                style: button,
                onPressed: () => _history(context),
                icon: const Icon(Icons.history, size: 18),
                label: Text(l10n.cardHistory, style: strong),
              ),
              if (canClose && enabled && !card.closed)
                TextButton.icon(
                  style: button,
                  onPressed: onClose,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(l10n.cardClose, style: strong),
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
  String? _error;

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
      // Said above the button, which stays free.
      setState(() => _error = _tasks ? l10n.cardNeedsTask : l10n.cardNeeds);
      return;
    }
    Navigator.pop(context, card);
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

  /// One half of the choice between a poll and a list.
  Widget _kind(bool tasks, IconData icon, String label) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = _tasks == tasks;
    final ink = chosen ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        selected: chosen,
        button: true,
        child: Material(
          color: chosen ? scheme.primary : Colors.transparent,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => setState(() => _tasks = tasks),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  Icon(icon, size: 18, color: ink),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint,
    int most, {
    Widget? icon,
  }) => TextField(
    controller: controller,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.next,
    inputFormatters: [LengthLimitingTextInputFormatter(most)],
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: icon,
      border: InputBorder.none,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final most = _tasks ? maxCardTasks : maxCardItems;
    return BrandScaffold(
      title: Text(l10n.cardNew),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainer,
                      shape: const StadiumBorder(),
                    ),
                    child: Row(
                      children: [
                        _kind(false, Icons.poll_outlined, l10n.cardPoll),
                        _kind(true, Icons.checklist, l10n.cardTasks),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  CardArt(
                    _tasks ? CardScene.tasks : CardScene.poll,
                    radius: 22,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
                      child: ListenableBuilder(
                        listenable: _title,
                        builder: (context, _) => Text(
                          _title.text.trim().isEmpty
                              ? (_tasks ? l10n.cardListHint : l10n.cardAskHint)
                              : _title.text.trim(),
                          style: TextStyle(
                            fontSize: 22,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                            color: Colors.white.withValues(
                              alpha: _title.text.trim().isEmpty ? 0.6 : 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _heading(_tasks ? l10n.cardListTitle : l10n.cardQuestion),
                  Panel(
                    child: _field(
                      _title,
                      _tasks ? l10n.cardListHint : l10n.cardAskHint,
                      maxCardTitle,
                    ),
                  ),
                  _heading(_tasks ? l10n.cardTasksHead : l10n.cardChoices),
                  Panel(
                    child: Column(
                      children: [
                        for (final (i, item) in _items.indexed) ...[
                          _field(
                            item,
                            _tasks
                                ? l10n.cardTask(i + 1)
                                : l10n.cardChoice(i + 1),
                            maxCardItem,
                            icon: Icon(
                              _tasks || _multiple
                                  ? Icons.check_box_outline_blank
                                  : Icons.radio_button_unchecked,
                              size: 22,
                              color: choiceColors[i % choiceColors.length],
                            ),
                          ),
                          Divider(height: 1, color: scheme.outlineVariant),
                        ],
                        if (_items.length < most)
                          ListTile(
                            leading: Icon(Icons.add, color: scheme.primary),
                            title: Text(
                              _tasks ? l10n.cardAddTask : l10n.cardAddChoice,
                              style: TextStyle(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                              ),
                            ),
                            onTap: () => setState(
                              () => _items.add(TextEditingController()),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!_tasks)
                    Panel(
                      child: SwitchListTile(
                        title: Text(
                          l10n.cardSeveral,
                          style: const TextStyle(fontSize: 14.5),
                        ),
                        value: _multiple,
                        onChanged: (on) => setState(() => _multiple = on),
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
                onPressed: _send,
                child: Text(l10n.send),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
