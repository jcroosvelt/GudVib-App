// What the administration pages share.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../core/widgets/menu_font.dart';
import '../auth/data/auth_repository.dart';
import 'admin_repository.dart';

String number(num value) => NumberFormat.decimalPattern('fr').format(value);

String day(BuildContext context, Object? at) {
  final date = DateTime.tryParse('$at')?.toLocal();
  return date == null
      ? ''
      : MaterialLocalizations.of(context).formatShortDate(date);
}

/// Sends a decision, then reads the pages again. False if it was refused.
Future<bool> adminDo(
  BuildContext context,
  WidgetRef ref,
  String method,
  String path, [
  Json? body,
  String done = 'C’est fait.',
]) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(adminRepositoryProvider)!.send(method, path, body);
    ref.invalidate(adminPageProvider);
    messenger.showSnackBar(SnackBar(content: Text(done)));
    return true;
  } on AuthFailure {
    messenger.showSnackBar(
      const SnackBar(content: Text('Action refusée. Réessayez.')),
    );
    return false;
  }
}

Future<bool> confirm(
  BuildContext context,
  String question,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// A page of the administration: its data, or why there is none.
class AdminPage extends ConsumerWidget {
  const AdminPage({
    super.key,
    required this.title,
    required this.path,
    required this.builder,
    this.search,
    this.floating,
  });

  final String title;
  final String path;
  final List<Widget> Function(BuildContext context, WidgetRef ref, Json data)
  builder;

  /// A search field over the page, when given its hint.
  final String? search;
  final Widget? floating;

  @override
  Widget build(BuildContext context, WidgetRef ref) => BrandScaffold(
    leading: const BackButton(),
    title: Text(title),
    floatingActionButton: floating,
    body: MenuFont(
      child: _Body(path: path, builder: builder, search: search),
    ),
  );
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.path, required this.builder, this.search});

  final String path;
  final List<Widget> Function(BuildContext context, WidgetRef ref, Json data)
  builder;
  final String? search;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  var _search = '';

  @override
  Widget build(BuildContext context) {
    final page = (widget.path, _search);
    final data = ref.watch(adminPageProvider(page));
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, Spacing.m, 14, 96),
      children: [
        if (widget.search case final hint?)
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.m),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: hint,
              ),
              onSubmitted: (text) => setState(() => _search = text.trim()),
            ),
          ),
        ...data.when(
          skipLoadingOnReload: true,
          data: (value) => widget.builder(context, ref, value),
          loading: () => const [
            Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (_, _) => [
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Le serveur n’a pas répondu.',
                textAlign: TextAlign.center,
              ),
            ),
            Center(
              child: OutlinedButton(
                onPressed: () => ref.invalidate(adminPageProvider(page)),
                child: const Text('Réessayer'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The white block of the pages, with a thin edge.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.s),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: padding == null
            ? child
            : Padding(padding: padding!, child: child),
      ),
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, Spacing.m, 6, Spacing.s),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

/// A short word about a line: Premium, suspended, verified.
class Mark extends StatelessWidget {
  const Mark(this.text, this.color, {super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(right: 6, top: 4),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        color: color,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class Nothing extends StatelessWidget {
  const Nothing(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}
