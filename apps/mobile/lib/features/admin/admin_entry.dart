import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/presentation/settings_widgets.dart';
import 'admin_repository.dart';
import 'admin_screen.dart';

/// The Administration button of the menu: there only for those who run the
/// service. French only, like the whole space behind it.
class AdminEntry extends ConsumerWidget {
  const AdminEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isAdminProvider).value != true) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
      child: Material(
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: adminGradient),
          child: ListTile(
            dense: true,
            iconColor: Colors.white,
            textColor: Colors.white,
            leading: const Icon(Icons.shield_outlined),
            title: const Text(
              'Administration',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            subtitle: const Text('Poste de pilotage'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              openSection(context, const AdminScreen());
              Scaffold.of(context).closeDrawer();
            },
          ),
        ),
      ),
    );
  }
}

const adminGradient = LinearGradient(
  colors: [Color(0xFF0B31B8), Color(0xFF7B2FF7)],
);
