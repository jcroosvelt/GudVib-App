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

/// Settings gathered on a rounded card under a coloured title.
class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    this.title,
    required this.children,
    this.note,
  });

  final String? title;
  final List<Widget> children;

  /// Explains the card, under it.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title case final title?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                    child: Text(
                      title,
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                for (final (index, child) in children.indexed) ...[
                  if (index > 0)
                    Divider(
                      height: 1,
                      indent: 20,
                      color: scheme.outlineVariant.withValues(alpha: .5),
                    ),
                  child,
                ],
              ],
            ),
          ),
          if (note case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                note,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

/// A row of a [SettingsCard]: what it sets, and either its value or a switch.
/// With both [onTap] and [onChanged], the row and the switch are touched apart.
class CardRow extends StatelessWidget {
  const CardRow(
    this.label, {
    super.key,
    this.hint,
    this.value,
    this.icon,
    this.iconColor,
    this.onTap,
    this.on,
    this.onChanged,
    this.danger = false,
  });

  final String label;
  final String? hint;

  /// Said at the end of the row, in colour.
  final String? value;
  final IconData? icon;

  /// A filled square behind the icon.
  final Color? iconColor;
  final VoidCallback? onTap;
  final bool? on;
  final ValueChanged<bool>? onChanged;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final toggles = on != null;
    final row = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      horizontalTitleGap: 18,
      leading: icon == null
          ? null
          : iconColor == null
          ? Icon(icon, size: 25)
          : Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: Colors.white),
            ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: danger ? scheme.error : null,
        ),
      ),
      subtitle: hint == null
          ? null
          : Text(hint!, style: const TextStyle(fontSize: 13)),
      trailing: value == null
          ? null
          // Never more than part of the line: a long value wraps.
          : ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.4,
              ),
              child: Text(
                value!,
                textAlign: TextAlign.end,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      onTap: onTap ?? (toggles ? () => onChanged!(!on!) : null),
    );
    if (!toggles) return row;
    return Row(
      children: [
        Expanded(child: row),
        if (onTap != null)
          Container(width: 1, height: 28, color: scheme.outlineVariant),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Semantics(
            label: label,
            child: Switch(value: on!, onChanged: onChanged),
          ),
        ),
      ],
    );
  }
}
