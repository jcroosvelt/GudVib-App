import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/status_animation.dart';
import '../../../core/widgets/status_style.dart';
import '../../../l10n/app_localizations.dart';
import '../../premium/premium.dart';

/// What the editor hands over to be published.
typedef StatusDraft = ({
  String text,
  int background,
  int font,
  TextEffect effect,
  TextMotion motion,
});

class TextStatusEditor extends StatefulWidget {
  const TextStatusEditor({
    super.key,
    this.onPublish,
    this.unrestricted = false,
  });

  /// The official accounts use every colour, font and motion.
  final bool unrestricted;

  /// True once published, which closes the editor. Null in the demo, where
  /// nothing is sent.
  final Future<bool> Function(StatusDraft draft)? onPublish;

  @override
  State<TextStatusEditor> createState() => _TextStatusEditorState();
}

class _TextStatusEditorState extends State<TextStatusEditor> {
  final _input = TextEditingController();
  var _background = [statusColors.first];
  String? _font;
  var _effect = TextEffect.none;
  var _motion = TextMotion.none;
  var _tab = 0;
  var _publishing = false;

  /// What this status uses that a free account may only try.
  List<String> _premium(AppLocalizations l10n) => [
    if (!premiumActive && !widget.unrestricted) ...[
      if (_background.length > 1) l10n.premiumGradient,
      if (_fontIndex >= freeFonts) l10n.premiumFont,
      if (_motion.premium) l10n.premiumMotion,
    ],
  ];

  int get _fontIndex => statusFonts.indexWhere((f) => f.$2 == _font);

  int get _backgroundIndex {
    final gradient = statusGradients.indexWhere(
      (g) => g.join() == _background.join(),
    );
    return gradient >= 0
        ? statusColors.length + gradient
        : statusColors.indexOf(_background.first);
  }

  Future<void> _publish() async {
    final l10n = AppLocalizations.of(context);
    final premium = _premium(l10n);
    if (premium.isEmpty) {
      final publish = widget.onPublish;
      if (publish == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Statut publié (démo : rien n’est envoyé)'),
          ),
        );
        return;
      }
      final navigator = Navigator.of(context);
      setState(() => _publishing = true);
      final done = await publish((
        text: _input.text.trim(),
        background: _backgroundIndex,
        font: _fontIndex < 0 ? 0 : _fontIndex,
        effect: _effect,
        motion: _motion,
      ));
      if (!mounted) return;
      if (done) {
        navigator.pop();
      } else {
        setState(() => _publishing = false);
      }
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.workspace_premium),
        title: const Text('GudVib Premium'),
        content: Text(l10n.premiumOnly(premium.join(', '))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.understood),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Widget _swatch(List<Color> colors, String label, {bool premium = false}) {
    final chosen = _background.join() == colors.join();
    return IconButton(
      tooltip: label,
      onPressed: () => setState(() => _background = colors),
      icon: Container(
        width: 34,
        height: 34,
        decoration: statusBackground(colors).copyWith(
          shape: BoxShape.circle,
          border: Border.all(
            color: chosen ? Theme.of(context).colorScheme.primary : Colors.grey,
            width: chosen ? 3 : 1,
          ),
        ),
        child: chosen
            ? Icon(Icons.check, size: 18, color: inkOn(colors))
            : premium && !premiumActive
            ? Icon(
                Icons.lock,
                size: 14,
                color: inkOn(colors),
                semanticLabel: 'Premium',
              )
            : null,
      ),
    );
  }

  Widget _chip(
    String label,
    bool chosen,
    VoidCallback onTap, {
    String? font,
    bool premium = false,
  }) => Padding(
    padding: const EdgeInsets.only(right: Spacing.s),
    child: ChoiceChip(
      avatar: premium && !premiumActive && !chosen
          ? const Icon(Icons.lock, size: 14, semanticLabel: 'Premium')
          : null,
      label: Text(label, style: TextStyle(fontFamily: font)),
      selected: chosen,
      onSelected: (_) => setState(onTap),
    ),
  );

  /// Everything stays on screen: nothing hides beyond the edge.
  Widget _grid(List<Widget> children) =>
      Wrap(alignment: WrapAlignment.center, runSpacing: 4, children: children);

  Widget _choices(AppLocalizations l10n) => switch (_tab) {
    0 => _grid([
      for (final (i, color) in statusColors.indexed)
        _swatch([color], l10n.colorNumber(i + 1)),
      for (final (i, colors) in statusGradients.indexed)
        _swatch(colors, l10n.gradientNumber(i + 1), premium: true),
    ]),
    1 => _grid([
      for (final (i, (label, font)) in statusFonts.indexed)
        _chip(
          label,
          _font == font,
          () => _font = font,
          font: font,
          premium: i >= freeFonts,
        ),
    ]),
    3 => _grid([
      for (final motion in TextMotion.values)
        _chip(
          motion.label,
          _motion == motion,
          () => _motion = motion,
          premium: motion.premium,
        ),
    ]),
    _ => _grid([
      for (final effect in TextEffect.values)
        _chip(effect.label, _effect == effect, () => _effect = effect),
    ]),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ink = inkOn(_background);
    final text = _input.text;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.textStatus),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Spacing.s),
            child: FilledButton(
              onPressed: text.trim().isEmpty || _publishing ? null : _publish,
              child: Text(l10n.publish),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Container(
                key: const ValueKey('preview'),
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: statusBackground(_background)
                    .copyWith(borderRadius: BorderRadius.circular(24)),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: AnimatedStatusText(
                    StyledStatusText(
                      text.isEmpty ? l10n.yourText : text,
                      font: _font,
                      effect: _effect,
                      color: ink,
                    ),
                    motion: _motion,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, Spacing.s, 12, 0),
              child: TextField(
                textCapitalization: TextCapitalization.sentences,
                controller: _input,
                maxLength: 200,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: l10n.writeStatus,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(l10n.tabBackground)),
                ButtonSegment(value: 1, label: Text(l10n.tabFont)),
                ButtonSegment(value: 2, label: Text(l10n.tabEffect)),
                ButtonSegment(value: 3, label: Text(l10n.tabMotion)),
              ],
              selected: {_tab},
              showSelectedIcon: false,
              onSelectionChanged: (tab) => setState(() => _tab = tab.first),
            ),
            SizedBox(
              height: 210,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _choices(l10n),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
