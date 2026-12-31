// A card that lives in a conversation: a poll or a list of tasks. It travels
// like any message; votes and ticks are small encrypted changes, and each
// device keeps the count. The sender of a change is known from the
// encryption, so one person has one voice.

const maxCardItems = 20;
const maxCardTasks = 50;
const maxCardTitle = 180;
const maxCardItem = 120;
const _maxHistory = 50;

/// How this account is written in the votes, ticks and history.
const myself = 'me';

typedef CardEvent = ({String by, DateTime at, String what, List<int> items});

class LivingCard {
  LivingCard({
    required this.tasks,
    required this.title,
    required this.items,
    this.multiple = false,
    Map<String, List<int>>? votes,
    Map<int, String>? done,
    this.closed = false,
    List<CardEvent>? history,
  }) : votes = votes ?? {},
       done = done ?? {},
       history = history ?? [];

  /// A list of tasks, otherwise a poll.
  final bool tasks;
  final String title;
  final List<String> items;

  /// A poll where several answers may be chosen.
  final bool multiple;

  /// By account, the answers chosen.
  final Map<String, List<int>> votes;

  /// By task, who ticked it.
  final Map<int, String> done;
  bool closed;
  final List<CardEvent> history;

  /// What lists, quotes, and older versions of the application show.
  String get label => '${tasks ? '✅' : '📊'} $title';

  int countOf(int item) =>
      votes.values.where((chosen) => chosen.contains(item)).length;

  static bool _fits(bool tasks, String title, List<String> items) =>
      title.trim().isNotEmpty &&
      title.length <= maxCardTitle &&
      items.length >= (tasks ? 1 : 2) &&
      items.length <= (tasks ? maxCardTasks : maxCardItems) &&
      items.every((i) => i.trim().isNotEmpty && i.length <= maxCardItem) &&
      (tasks ||
          items.map((i) => i.toLowerCase()).toSet().length == items.length);

  /// Null when what was written cannot make a card.
  static LivingCard? create({
    required bool tasks,
    required String title,
    required List<String> items,
    bool multiple = false,
  }) {
    final kept = [
      for (final item in items)
        if (item.trim().isNotEmpty) item.trim(),
    ];
    return _fits(tasks, title.trim(), kept)
        ? LivingCard(
            tasks: tasks,
            title: title.trim(),
            items: kept,
            multiple: !tasks && multiple,
          )
        : null;
  }

  /// What travels when the card is sent: never its votes.
  Map<String, Object?> definition() => {
    'kind': tasks ? 'tasks' : 'poll',
    'title': title,
    'items': items,
    if (multiple) 'multiple': true,
  };

  /// A card as received: it starts with no vote, whatever it says.
  static LivingCard? received(Object? json) {
    if (json
        case {
          'kind': final String kind,
          'title': final String title,
          'items': final List<Object?> items,
        }
        when (kind == 'poll' || kind == 'tasks') &&
            items.every((i) => i is String)) {
      final list = items.cast<String>().toList();
      final tasks = kind == 'tasks';
      if (!_fits(tasks, title, list)) return null;
      return LivingCard(
        tasks: tasks,
        title: title,
        items: list,
        multiple: !tasks && json['multiple'] == true,
      );
    }
    return null;
  }

  bool _item(Object? i) => i is int && i >= 0 && i < items.length;

  /// Applies what [sender] did. [mayClose] for its author and administrators.
  void apply(
    String sender,
    Map<String, Object?> change, {
    bool mayClose = false,
    DateTime? at,
  }) {
    if (closed) return;
    final String what;
    var about = <int>[];
    switch (change['type']) {
      case 'vote' when !tasks:
        final choices = change['choices'];
        if (choices is! List || !choices.every(_item)) return;
        final chosen = choices.cast<int>().toSet().toList()..sort();
        if (!multiple && chosen.length > 1) return;
        if (chosen.isEmpty) {
          if (votes.remove(sender) == null) return;
          what = 'unvote';
        } else {
          if (votes[sender]?.join(',') == chosen.join(',')) return;
          votes[sender] = chosen;
          what = 'vote';
          about = chosen;
        }
      case 'task' when tasks:
        final item = change['item'];
        final ticked = change['done'];
        if (!_item(item) || ticked is! bool) return;
        if (done.containsKey(item) == ticked) return;
        ticked ? done[item! as int] = sender : done.remove(item);
        what = ticked ? 'done' : 'undone';
        about = [item! as int];
      case 'close' when mayClose:
        closed = true;
        what = 'close';
      default:
        return;
    }
    history.add((
      by: sender,
      at: at ?? DateTime.now(),
      what: what,
      items: about,
    ));
    if (history.length > _maxHistory) history.removeAt(0);
  }

  Map<String, Object?> toJson() => {
    ...definition(),
    if (votes.isNotEmpty) 'votes': votes,
    if (done.isNotEmpty)
      'done': {for (final e in done.entries) '${e.key}': e.value},
    if (closed) 'closed': true,
    if (history.isNotEmpty)
      'history': [
        for (final e in history)
          {
            'by': e.by,
            'at': e.at.toUtc().toIso8601String(),
            'what': e.what,
            'items': e.items,
          },
      ],
  };

  static LivingCard? fromJson(Object? json) {
    final card = received(json);
    if (card == null) return null;
    final kept = json! as Map;
    (kept['votes'] as Map?)?.forEach((by, chosen) {
      card.votes[by as String] = (chosen as List).cast<int>().toList();
    });
    (kept['done'] as Map?)?.forEach((item, by) {
      card.done[int.parse(item as String)] = by as String;
    });
    card.closed = kept['closed'] == true;
    for (final e in (kept['history'] as List?) ?? const []) {
      final event = e as Map;
      card.history.add((
        by: event['by'] as String,
        at: DateTime.parse(event['at'] as String).toLocal(),
        what: event['what'] as String,
        items: (event['items'] as List).cast<int>().toList(),
      ));
    }
    return card;
  }
}
