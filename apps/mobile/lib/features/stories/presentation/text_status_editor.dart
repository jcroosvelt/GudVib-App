import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_animation.dart';
import '../../../core/widgets/status_style.dart';
import '../../../l10n/app_localizations.dart';
import '../../scheduled/schedule_ui.dart';
import '../../scheduled/scheduled.dart';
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
    this.onSchedule,
    this.unrestricted = false,
  });

  /// The official accounts use every colour, font and motion.
  final bool unrestricted;

  /// True once published, which closes the editor. Null in the demo, where
  /// nothing is sent.
  final Future<bool> Function(StatusDraft draft)? onPublish;

  /// After a long press on publish. Null where nothing can be kept for later.
  final Future<bool> Function(StatusDraft draft, Schedule schedule)? onSchedule;

  @override
  State<TextStatusEditor> createState() => _TextStatusEditorState();
}

class _TextStatusEditorState extends State<TextStatusEditor> {
  final _input = TextEditingController();
  late final _focus = FocusNode()..addListener(() => setState(() {}));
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

  StatusDraft get _draft => (
    text: _input.text.trim(),
    background: _backgroundIndex,
    font: _fontIndex < 0 ? 0 : _fontIndex,
    effect: _effect,
    motion: _motion,
  );

  Future<void> _publishLater() async {
    // What may not be published now may not be kept for later either.
    if (_premium(AppLocalizations.of(context)).isNotEmpty) return _publish();
    final navigator = Navigator.of(context);
    final schedule = await pickSchedule(context);
    if (schedule == null || !mounted) return;
    if (await widget.onSchedule!(_draft, schedule) && mounted) navigator.pop();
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
      final done = await publish(_draft);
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
    _focus.dispose();
    super.dispose();
  }

  /// A choice made is shown at once on the card: the keyboard goes away.
  void _choose(VoidCallback change) {
    _focus.unfocus();
    setState(change);
  }

  Widget _swatch(List<Color> colors, String label, {bool premium = false}) {
    final chosen = _background.join() == colors.join();
    return IconButton(
      tooltip: label,
      padding: const EdgeInsets.all(4),
      onPressed: () => _choose(() => _background = colors),
      icon: Container(
        width: chosen ? 40 : 32,
        height: chosen ? 40 : 32,
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: chosen ? 3 : 1.5),
        ),
        child: ClipOval(
          child: StatusBackdrop(
            colors,
            child: premium && !premiumActive && !chosen
                ? Icon(
                    Icons.lock,
                    size: 13,
                    color: inkOn(colors),
                    semanticLabel: 'Premium',
                  )
                : null,
          ),
        ),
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
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: TextButton.icon(
      onPressed: () => _choose(onTap),
      style: TextButton.styleFrom(
        backgroundColor: chosen ? Colors.white : Colors.white12,
        foregroundColor: chosen ? Colors.black : Colors.white,
        shape: const StadiumBorder(),
      ),
      icon: premium && !premiumActive && !chosen
          ? const Icon(Icons.lock, size: 13, semanticLabel: 'Premium')
          : null,
      label: Text(label, style: TextStyle(fontFamily: font, fontSize: 15)),
    ),
  );

  Widget _row(List<Widget> children) => SizedBox(
    height: 54,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children: children),
    ),
  );

  /// The backgrounds on two lines, the Premium scenes first; the other
  /// choices on one.
  Widget _strip(AppLocalizations l10n) => Column(
    key: ValueKey(_tab),
    mainAxisAlignment: MainAxisAlignment.center,
    children: _tab == 0
        ? [
            _row([
              for (final (i, colors) in statusGradients.indexed)
                _swatch(colors, l10n.gradientNumber(i + 1), premium: true),
            ]),
            _row([
              for (final (i, color) in statusColors.indexed)
                _swatch([color], l10n.colorNumber(i + 1)),
            ]),
          ]
        : [_row(_choices(l10n))],
  );

  List<Widget> _choices(AppLocalizations l10n) => switch (_tab) {
    1 => [
      for (final (i, (label, font)) in statusFonts.indexed)
        _chip(
          label,
          _font == font,
          () => _font = font,
          font: font,
          premium: i >= freeFonts,
        ),
    ],
    3 => [
      for (final motion in TextMotion.values)
        _chip(
          motion.label,
          _motion == motion,
          () => _motion = motion,
          premium: motion.premium,
        ),
    ],
    _ => [
      for (final effect in TextEffect.values)
        _chip(effect.label, _effect == effect, () => _effect = effect),
    ],
  };

  Widget _tool(int tab, IconData icon, String label) => IconButton(
    tooltip: label,
    isSelected: _tab == tab,
    onPressed: () => setState(() => _tab = tab),
    style: IconButton.styleFrom(
      foregroundColor: _tab == tab ? Colors.black : Colors.white,
      backgroundColor: _tab == tab ? Colors.white : Colors.transparent,
    ),
    icon: Icon(icon),
  );

  /// The words themselves: typed on the colour, then shown as they will be.
  Widget _card(AppLocalizations l10n) {
    final ink = inkOn(_background);
    final text = _input.text;
    final style = TextStyle(
      color: ink,
      fontSize: 32,
      height: 1.3,
      fontFamily: _font,
      fontWeight: _font == null ? FontWeight.w800 : FontWeight.w400,
    );
    final writing = _focus.hasFocus || text.isEmpty;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _focus.requestFocus,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Kept in place while hidden, so a tap finds it again.
              Opacity(
                opacity: writing ? 1 : 0,
                child: TextField(
                  controller: _input,
                  focusNode: _focus,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  textAlign: TextAlign.center,
                  style: style,
                  cursorColor: ink,
                  maxLength: 200,
                  minLines: 1,
                  maxLines: null,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: l10n.writeStatus,
                    hintStyle: style.copyWith(
                      color: ink.withValues(alpha: 0.55),
                      fontSize: 24,
                    ),
                    counterText: '',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              if (!writing)
                IgnorePointer(
                  child: AnimatedStatusText(
                    StyledStatusText(
                      text,
                      font: _font,
                      effect: _effect,
                      color: ink,
                    ),
                    motion: _motion,
                  ),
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
    final ready = _input.text.trim().isNotEmpty && !_publishing;
    return Scaffold(
      backgroundColor: const Color(0xFF0D0F14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0F14),
        foregroundColor: Colors.white,
        title: Text(
          l10n.textStatus,
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                key: const ValueKey('preview'),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: StatusBackdrop(
                    _background,
                    child: SizedBox.expand(child: _card(l10n)),
                  ),
                ),
              ),
            ),
            SizedBox(height: 112, child: _strip(l10n)),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 12, 8),
              child: Row(
                children: [
                  _tool(0, Icons.palette_outlined, l10n.tabBackground),
                  _tool(1, Icons.text_fields, l10n.tabFont),
                  _tool(2, Icons.auto_awesome_outlined, l10n.tabEffect),
                  _tool(3, Icons.animation, l10n.tabMotion),
                  const Spacer(),
                  IconButton.filled(
                    tooltip: l10n.publish,
                    iconSize: 26,
                    padding: const EdgeInsets.all(14),
                    style: IconButton.styleFrom(
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.white12,
                      disabledForegroundColor: Colors.white38,
                    ),
                    onPressed: ready ? _publish : null,
                    onLongPress: widget.onSchedule == null
                        ? null
                        : _publishLater,
                    icon: const Icon(Icons.send),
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
