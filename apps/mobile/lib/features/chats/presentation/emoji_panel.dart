// The emoji library of the conversations: every emoji this phone can draw, by
// family, with a search in the four languages of the application.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../emoji/emoji_font.dart';

import '../../../l10n/app_localizations.dart';
import '../../auth/auth_controller.dart';

class EmojiEntry {
  const EmojiEntry(this.group, this.emoji, this.skins, this.words);

  /// The family, as Unicode numbers them.
  final int group;
  final String emoji;

  /// The same, in the other skin colours.
  final List<String> skins;

  /// What it is called, in every language, without accents.
  final String words;
}

/// The families in the order they are offered. 2 holds no emoji of its own.
const _groups = [0, 1, 3, 4, 5, 6, 7, 8, 9];

/// The words to look for: without accents, as the library writes them.
String _plain(String text) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿœ';
  const to = [
    'a',
    'a',
    'a',
    'a',
    'a',
    'a',
    'c',
    'e',
    'e',
    'e',
    'e',
    'i',
    'i',
    'i',
    'i', //
    'n', 'o', 'o', 'o', 'o', 'o', 'u', 'u', 'u', 'u', 'y', 'y', 'oe',
  ];
  final out = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final at = from.indexOf(char);
    out.write(at < 0 ? char : to[at]);
  }
  return out.toString().replaceAll(RegExp("['’]"), ' ').trim();
}

/// Those whose words begin with every word typed.
List<EmojiEntry> searchEmojis(List<EmojiEntry> all, String query) {
  final terms = _plain(query).split(RegExp(r'\s+'));
  return [
    for (final entry in all)
      if (terms.every((term) => entry.words.contains(' $term'))) entry,
  ];
}

const _platform = MethodChannel('gudvib/emoji');

/// Android draws only the emojis of its version: the others would show as empty
/// boxes, so they are left out.
Future<List<EmojiEntry>> _drawable(List<EmojiEntry> all) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return all;
  try {
    final asked = [
      for (final entry in all) ...[entry.emoji, ...entry.skins],
    ];
    final known = await _platform.invokeListMethod<bool>('supported', asked);
    if (known == null || known.length != asked.length) return all;
    final drawn = {
      for (var i = 0; i < asked.length; i++)
        if (known[i]) asked[i],
    };
    return [
      for (final entry in all)
        if (drawn.contains(entry.emoji))
          EmojiEntry(entry.group, entry.emoji, [
            for (final skin in entry.skins)
              if (drawn.contains(skin)) skin,
          ], entry.words),
    ];
  } on PlatformException {
    return all;
  } on MissingPluginException {
    return all;
  }
}

/// The newest of all, which the fetched drawings do not have yet.
const _notFetched = {
  0x1f6d8, 0x1f6d9, 0x1fa8a, 0x1fa8b, 0x1fa8c, 0x1fa8d, 0x1fa8e, 0x1fac8, //
  0x1facc, 0x1facd, 0x1fadd, 0x1faea, 0x1faeb, 0x1faef, 0x1faf9, 0x1fafa,
};

bool _fetched(String emoji) => !emoji.runes.any(_notFetched.contains);

final emojiLibraryProvider = FutureProvider<List<EmojiEntry>>((ref) async {
  // With the fetched drawings, the age of the phone no longer limits the list.
  final recent = ref.watch(emojiFontProvider) == EmojiFontState.ready;
  final raw = await rootBundle.loadString('assets/emoji/emoji.json');
  final all = [
    for (final row in jsonDecode(raw) as List)
      if (row case [
        final int group,
        final String emoji,
        final List<Object?> skins,
        ...final List<Object?> words,
      ])
        EmojiEntry(group, emoji, skins.cast<String>(), ' ${words.join(' ')}'),
  ];
  if (!recent) return _drawable(all);
  return [
    for (final entry in all)
      if (_fetched(entry.emoji))
        EmojiEntry(
          entry.group,
          entry.emoji,
          entry.skins.where(_fetched).toList(),
          entry.words,
        ),
  ];
});

const _recentKey = 'gudvib.emoji.recent';
const _recentKept = 32;

/// The emojis used last, the newest first.
class RecentEmojis extends Notifier<List<String>> {
  @override
  List<String> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    try {
      final raw = await ref.read(accountStoreProvider).read(_recentKey);
      if (raw != null && state.isEmpty) state = raw.split(' ');
    } catch (_) {
      // Only the list of the last ones: nothing is lost without it.
    }
  }

  Future<void> add(String emoji) async {
    state = [
      emoji,
      ...state.where((other) => other != emoji),
    ].take(_recentKept).toList();
    try {
      await ref.read(accountStoreProvider).write(_recentKey, state.join(' '));
    } catch (_) {
      // Kept for this time only.
    }
  }
}

final recentEmojisProvider = NotifierProvider<RecentEmojis, List<String>>(
  RecentEmojis.new,
);

class EmojiPanel extends ConsumerStatefulWidget {
  const EmojiPanel({required this.onPick, this.onBackspace, super.key});

  final ValueChanged<String> onPick;

  /// Shown beside the search where emojis are written into a text.
  final VoidCallback? onBackspace;

  @override
  ConsumerState<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends ConsumerState<EmojiPanel> {
  final _search = TextEditingController();

  /// Null until chosen: the last used if any, else the faces.
  int? _group;

  /// The family of the last used ones.
  static const _recent = -1;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(String emoji) {
    widget.onPick(emoji);
    ref.read(recentEmojisProvider.notifier).add(emoji);
  }

  Future<void> _skins(EmojiEntry entry) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final emoji in [entry.emoji, ...entry.skins])
                IconButton(
                  onPressed: () => Navigator.pop(context, emoji),
                  icon: Text(emoji, style: const TextStyle(fontSize: 28)),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) _pick(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final all = ref.watch(emojiLibraryProvider).value;
    final recent = ref.watch(recentEmojisProvider);
    final group = _group ?? (recent.isEmpty ? _groups.first : _recent);
    final typed = _search.text.trim();
    final families = [
      (_recent, Icons.history, l10n.emojiRecent),
      (0, Icons.sentiment_satisfied_alt, l10n.emojiSmileys),
      (1, Icons.emoji_people, l10n.emojiPeople),
      (3, Icons.pets, l10n.emojiAnimals),
      (4, Icons.restaurant, l10n.emojiFood),
      (5, Icons.directions_car_outlined, l10n.emojiTravel),
      (6, Icons.sports_soccer, l10n.emojiActivities),
      (7, Icons.lightbulb_outline, l10n.emojiObjects),
      (8, Icons.favorite_border, l10n.emojiSymbols),
      (9, Icons.flag_outlined, l10n.emojiFlags),
    ];
    final List<EmojiEntry> shown;
    if (all == null) {
      shown = const [];
    } else if (typed.isNotEmpty) {
      shown = searchEmojis(all, typed);
    } else if (group == _recent) {
      shown = [
        for (final emoji in recent) EmojiEntry(_recent, emoji, const [], ''),
      ];
    } else {
      shown = [
        for (final entry in all)
          if (entry.group == group) entry,
      ];
    }
    final drawings = ref.watch(emojiFontProvider);
    // A ground of its own: nothing of the wallpaper behind the emojis.
    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 3,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (drawings != EmojiFontState.ready &&
              defaultTargetPlatform == TargetPlatform.android &&
              !kIsWeb)
            ListTile(
              dense: true,
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(l10n.emojiModern(emojiFontMegabytes)),
              trailing: drawings == EmojiFontState.loading
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : FilledButton.tonal(
                      onPressed: ref.read(emojiFontProvider.notifier).fetch,
                      child: Text(l10n.emojiModernGet),
                    ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l10n.emojiSearch,
                      isDense: true,
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                ),
                if (widget.onBackspace case final backspace?)
                  IconButton(
                    tooltip: l10n.delete,
                    onPressed: backspace,
                    icon: const Icon(Icons.backspace_outlined, size: 20),
                  ),
              ],
            ),
          ),
          Expanded(
            child: all == null
                ? const Center(child: CircularProgressIndicator())
                : shown.isEmpty
                ? Center(child: Text(l10n.emojiNone))
                : GridView.builder(
                    // Another family starts at its top.
                    key: ValueKey((group, typed)),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 46,
                        ),
                    itemCount: shown.length,
                    itemBuilder: (context, index) {
                      final entry = shown[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _pick(entry.emoji),
                        onLongPress: entry.skins.isEmpty
                            ? null
                            : () => _skins(entry),
                        child: Center(
                          child: Text(
                            entry.emoji,
                            style: const TextStyle(fontSize: 26),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Row(
            children: [
              for (final (id, icon, label) in families)
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      _group = id;
                      _search.clear();
                    }),
                    child: Tooltip(
                      message: label,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Icon(
                          icon,
                          size: 20,
                          color: id == group && typed.isEmpty
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
