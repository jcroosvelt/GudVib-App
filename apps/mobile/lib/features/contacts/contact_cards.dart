import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';

/// What the owner wrote about a contact. It stays on this device: the server
/// never holds anyone's number or address.
class ContactCard {
  const ContactCard({this.name = '', this.phone = '', this.email = ''});

  factory ContactCard.fromJson(Map<String, Object?> json) => ContactCard(
    name: json['name'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    email: json['email'] as String? ?? '',
  );

  final String name;
  final String phone;
  final String email;

  Map<String, String> toJson() => {
    'name': name,
    'phone': phone,
    'email': email,
  };

  /// A card opened from a search keeps the number or address that was typed.
  factory ContactCard.found(String name, String query) {
    final text = query.trim();
    return ContactCard(
      name: name,
      email: RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text) ? text : '',
      phone: RegExp(r'^(\+|00)[0-9\s().-]{8,}$').hasMatch(text) ? text : '',
    );
  }
}

/// The cards of the signed-in account, by username.
class ContactCards extends AsyncNotifier<Map<String, ContactCard>> {
  String get _key {
    final auth = ref.read(authProvider);
    final me = auth is SignedIn ? auth.account.username : '';
    return 'contact_cards.$me';
  }

  @override
  Future<Map<String, ContactCard>> build() async {
    ref.watch(authProvider);
    final saved = await ref.watch(accountStoreProvider).read(_key);
    if (saved == null) return {};
    return {
      for (final entry in (jsonDecode(saved) as Map).entries)
        entry.key as String: ContactCard.fromJson((entry.value as Map).cast()),
    };
  }

  /// A null card forgets it.
  Future<void> put(String username, ContactCard? card) async {
    final cards = {...await future};
    if (card == null) {
      cards.remove(username);
    } else {
      cards[username] = card;
    }
    await ref
        .read(accountStoreProvider)
        .write(
          _key,
          jsonEncode({for (final e in cards.entries) e.key: e.value.toJson()}),
        );
    state = AsyncData(cards);
  }
}

final contactCardsProvider =
    AsyncNotifierProvider<ContactCards, Map<String, ContactCard>>(
      ContactCards.new,
    );

/// The contact sheet; null when closed without saving.
Future<ContactCard?> editContactCard(
  BuildContext context,
  String username,
  ContactCard card,
) => showModalBottomSheet<ContactCard>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _CardForm(username, card),
);

class _CardForm extends StatefulWidget {
  const _CardForm(this.username, this.card);

  final String username;
  final ContactCard card;

  @override
  State<_CardForm> createState() => _CardFormState();
}

class _CardFormState extends State<_CardForm> {
  late final _name = TextEditingController(text: widget.card.name);
  late final _phone = TextEditingController(text: widget.card.phone);
  late final _email = TextEditingController(text: widget.card.email);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget field(
      TextEditingController controller,
      String label,
      IconData icon,
      TextInputType type,
      int max,
    ) => TextField(
      controller: controller,
      keyboardType: type,
      inputFormatters: [LengthLimitingTextInputFormatter(max)],
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Spacing.l,
        0,
        Spacing.l,
        Spacing.l + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Spacing.m,
          children: [
            Text('@${widget.username}'),
            field(
              _name,
              l10n.contactName,
              Icons.person_outline,
              TextInputType.name,
              60,
            ),
            field(
              _phone,
              l10n.phoneNumber,
              Icons.phone_outlined,
              TextInputType.phone,
              30,
            ),
            field(
              _email,
              l10n.email,
              Icons.mail_outline,
              TextInputType.emailAddress,
              254,
            ),
            Text(
              l10n.contactCardPrivate,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                ContactCard(
                  name: _name.text.trim(),
                  phone: _phone.text.trim(),
                  email: _email.text.trim(),
                ),
              ),
              child: Text(l10n.saveContact),
            ),
          ],
        ),
      ),
    );
  }
}
