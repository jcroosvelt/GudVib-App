// Demo only: statuses have no server yet, nothing is published.
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/status_animation.dart';
import '../../../core/widgets/status_style.dart';

class TextStatusEditor extends StatefulWidget {
  const TextStatusEditor({super.key});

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

  /// What this status uses that a free account may only try.
  List<String> get _premium => [
    if (_background.length > 1) 'le dégradé',
    if (statusFonts.indexWhere((f) => f.$2 == _font) >= freeFonts) 'la police',
    if (_motion.premium) 'l’animation',
  ];

  void _publish() {
    if (_premium.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Statut publié (démo : rien n’est envoyé)'),
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.workspace_premium),
        title: const Text('GudVib Premium'),
        content: Text(
          'Réservé au Premium : ${_premium.join(', ')}. '
          'Choisissez un élément gratuit ou passez au Premium.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Compris'),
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
            : premium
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
      avatar: premium && !chosen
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

  Widget _choices() => switch (_tab) {
    0 => _grid([
      for (final (i, color) in statusColors.indexed)
        _swatch([color], 'Couleur ${i + 1}'),
      for (final (i, colors) in statusGradients.indexed)
        _swatch(colors, 'Dégradé ${i + 1}', premium: true),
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
    final ink = inkOn(_background);
    final text = _input.text;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statut texte'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Spacing.s),
            child: FilledButton(
              onPressed: text.trim().isEmpty ? null : _publish,
              child: const Text('Publier'),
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
                      text.isEmpty ? 'Votre texte' : text,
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
                controller: _input,
                maxLength: 200,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Écrivez votre statut…',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Fond')),
                ButtonSegment(value: 1, label: Text('Police')),
                ButtonSegment(value: 2, label: Text('Effet')),
                ButtonSegment(value: 3, label: Text('Animé')),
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
                  child: _choices(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
