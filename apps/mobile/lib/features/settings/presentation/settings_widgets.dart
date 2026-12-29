import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/menu_font.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/coming_soon.dart';

void openSection(BuildContext context, Widget screen) => Navigator.of(
  context,
  rootNavigator: true,
).push(MaterialPageRoute<void>(builder: (_) => screen));

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;

  /// In place of the arrow.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 26),
    horizontalTitleGap: 22,
    leading: Icon(icon, size: 25),
    title: Text(
      label,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
    ),
    subtitle: value == null ? null : Text(value!),
    trailing: trailing ?? const Icon(Icons.chevron_right),
    onTap: onTap ?? () => comingSoon(context),
  );
}

/// A page of settings.
class SectionPage extends StatelessWidget {
  const SectionPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => BrandScaffold(
    leading: const BackButton(),
    title: Text(title),
    body: MenuFont(
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.s),
        children: children,
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(26, Spacing.m, 26, 4),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// A switch of a feature that is not connected yet (demo only): it moves, and
/// nothing is saved.
class DemoSwitch extends StatefulWidget {
  const DemoSwitch(
    this.label, {
    super.key,
    this.hint,
    this.initial = true,
    this.enabled = true,
  });

  final String label;
  final String? hint;
  final bool initial;
  final bool enabled;

  @override
  State<DemoSwitch> createState() => _DemoSwitchState();
}

class _DemoSwitchState extends State<DemoSwitch> {
  late var _on = widget.initial;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 26),
    title: Text(widget.label),
    subtitle: widget.hint == null ? null : Text(widget.hint!),
    value: _on,
    onChanged: widget.enabled ? (on) => setState(() => _on = on) : null,
  );
}

/// A choice of a feature that is not connected yet (demo only).
class DemoChoice extends StatefulWidget {
  const DemoChoice(this.label, this.options, {super.key});

  final String label;
  final List<String> options;

  @override
  State<DemoChoice> createState() => _DemoChoiceState();
}

class _DemoChoiceState extends State<DemoChoice> {
  late var _value = widget.options.first;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 26),
    title: Text(widget.label),
    subtitle: Text(_value),
    onTap: () async {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(widget.label),
          children: [
            for (final option in widget.options)
              ListTile(
                title: Text(option),
                onTap: () => Navigator.pop(context, option),
              ),
          ],
        ),
      );
      if (choice != null && mounted) setState(() => _value = choice);
    },
  );
}
