import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../l10n/app_localizations.dart';

/// Opened by the "new message" button. People are found by username: GudVib
/// never reads the phone book and has no phone numbers.
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final query = _query.toLowerCase().replaceFirst('@', '');
    final contacts = Demo.contacts
        .where(
          (c) =>
              c.name.toLowerCase().contains(query) ||
              c.username.contains(query),
        )
        .toList();

    Widget action(IconData icon, String label, VoidCallback onTap) => ListTile(
      minVerticalPadding: 8,
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        child: Icon(icon),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      onTap: onTap,
    );

    return BrandScaffold(
      title: Text(l10n.newMessage),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.m),
        children: [
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: TextField(
              inputFormatters: [LengthLimitingTextInputFormatter(100)],
              autocorrect: false,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: l10n.searchPeople,
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                border: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: BorderRadius.circular(Spacing.l),
                ),
              ),
            ),
          ),
          action(Icons.group_add, l10n.newGroup, () => comingSoon(context)),
          action(
            Icons.person_add,
            l10n.addContact,
            () => context.push(Routes.people),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.m,
              Spacing.m,
              Spacing.m,
              Spacing.s,
            ),
            child: Text(
              l10n.yourContacts,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (contacts.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Spacing.l),
              child: Text(l10n.nobodyFound, textAlign: TextAlign.center),
            ),
          for (final contact in contacts)
            ListTile(
              leading: Avatar(contact.name),
              title: PremiumName(
                contact.name,
                username: contact.username,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('@${contact.username}'),
              onTap: () => context.pushReplacement(Routes.chat(contact.id)),
            ),
        ],
      ),
    );
  }
}
