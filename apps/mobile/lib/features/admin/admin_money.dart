// Prices, gift codes and payments.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/data/auth_repository.dart';
import 'admin_repository.dart';
import 'admin_widgets.dart';

class AdminMoneyScreen extends StatelessWidget {
  const AdminMoneyScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const AdminPage(title: 'Premium', path: 'premium', builder: _money);
}

String _length(Object? months) => switch (months) {
  1 => '1 mois',
  12 => '1 an',
  _ => '$months mois',
};

const _methods = {
  'carte': 'Carte',
  'moncash': 'MonCash',
  'natcash': 'NatCash',
  'kashpaw': 'Kashpaw',
};

List<Widget> _money(BuildContext context, WidgetRef ref, Json data) {
  final plans = itemsOf(data, 'plans');
  final gifts = itemsOf(data, 'gifts');
  final payments = itemsOf(data, 'payments');
  return [
    const Heading('Prix des abonnements'),
    if (plans.isEmpty) const Nothing('Aucun prix : le paiement reste fermé.'),
    for (final plan in plans)
      Panel(
        child: ListTile(
          title: Text(_length(plan['months'])),
          subtitle: Text(plan['active'] == true ? 'Proposé' : 'Retiré'),
          trailing: Text(
            '${number(plan['amountHtg'] as num)} HTG',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          onTap: () => _price(context, ref, plan),
        ),
      ),
    OutlinedButton.icon(
      onPressed: () => _price(context, ref, null),
      icon: const Icon(Icons.add),
      label: const Text('Ajouter un prix'),
    ),
    const Heading('Codes cadeaux'),
    for (final gift in gifts)
      Panel(
        child: ListTile(
          title: Text(
            '${gift['code']}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          subtitle: Text(
            '${_length(gift['months'])} · ${gift['used']} sur ${gift['uses']}'
            '${'${gift['note']}'.isEmpty ? '' : ' · ${gift['note']}'}'
            '${gift['active'] == true ? '' : ' · fermé'}',
          ),
          trailing: IconButton(
            tooltip: 'Copier',
            icon: const Icon(Icons.copy),
            onPressed: () => _copy(context, '${gift['code']}'),
          ),
          onLongPress: gift['active'] != true
              ? null
              : () async {
                  if (await confirm(
                        context,
                        'Fermer le code ${gift['code']} ?',
                        'Fermer',
                      ) &&
                      context.mounted) {
                    await adminDo(
                      context,
                      ref,
                      'DELETE',
                      'gifts/${gift['code']}',
                    );
                  }
                },
        ),
      ),
    OutlinedButton.icon(
      onPressed: () => _newGift(context, ref),
      icon: const Icon(Icons.card_giftcard),
      label: const Text('Créer un code cadeau'),
    ),
    if (gifts.any((g) => g['active'] == true))
      const Padding(
        padding: EdgeInsets.all(6),
        child: Text(
          'Appui long sur un code pour le fermer.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12),
        ),
      ),
    const Heading('Derniers paiements'),
    if (payments.isEmpty) const Nothing('Aucun paiement pour le moment.'),
    for (final payment in payments)
      Panel(
        child: ListTile(
          leading: Icon(
            payment['paid'] == true
                ? Icons.check_circle
                : Icons.hourglass_empty,
            color: payment['paid'] == true ? Colors.green : Colors.orange,
          ),
          title: Text('@${payment['username']}'),
          subtitle: Text(
            '${_length(payment['months'])} · '
            '${_methods[payment['method']] ?? payment['method']} · '
            '${day(context, payment['at'])}',
          ),
          trailing: Text('${number(payment['amountHtg'] as num)} HTG'),
        ),
      ),
  ];
}

void _copy(BuildContext context, String code) {
  Clipboard.setData(ClipboardData(text: code));
  ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Code copié.')));
}

Widget _field(TextEditingController controller, String label) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label),
  ),
);

Future<bool> _form(
  BuildContext context,
  String title,
  List<Widget> fields,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: fields),
        ),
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

Future<void> _price(BuildContext context, WidgetRef ref, Json? plan) async {
  final months = TextEditingController(text: '${plan?['months'] ?? 1}');
  final amount = TextEditingController(text: '${plan?['amountHtg'] ?? ''}');
  var active = plan?['active'] as bool? ?? true;
  final save = await _form(context, plan == null ? 'Nouveau prix' : 'Prix', [
    if (plan == null) _field(months, 'Durée en mois'),
    _field(amount, 'Prix en gourdes (20 au moins)'),
    StatefulBuilder(
      builder: (context, update) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Proposé aux utilisateurs'),
        value: active,
        onChanged: (value) => update(() => active = value),
      ),
    ),
  ], 'Enregistrer');
  if (save && context.mounted) {
    final length = int.tryParse(months.text) ?? 0;
    final price = int.tryParse(amount.text) ?? 0;
    if (length < 1 || length > 24 || price < 20) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('De 1 à 24 mois, et au moins 20 gourdes.'),
        ),
      );
    } else {
      await adminDo(context, ref, 'PUT', 'plans', {
        'months': length,
        'amountHtg': price,
        'active': active,
      }, 'Prix enregistré.');
    }
  }
}

Future<void> _newGift(BuildContext context, WidgetRef ref) async {
  final months = TextEditingController(text: '1');
  final uses = TextEditingController(text: '10');
  final note = TextEditingController();
  final save = await _form(context, 'Code cadeau', [
    _field(months, 'Mois offerts'),
    _field(uses, 'Nombre de personnes'),
    TextField(
      controller: note,
      maxLength: 80,
      decoration: const InputDecoration(labelText: 'Pour quoi (facultatif)'),
    ),
  ], 'Créer');
  if (!save || !context.mounted) return;
  try {
    final answer = await ref.read(adminRepositoryProvider)!.send(
      'POST',
      'gifts',
      {
        'months': (int.tryParse(months.text) ?? 1).clamp(1, 24),
        'uses': (int.tryParse(uses.text) ?? 1).clamp(1, 10000),
        'note': note.text.trim(),
      },
    );
    ref.invalidate(adminPageProvider);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Code créé'),
        content: SelectableText(
          '${answer['code']}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: 3,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
          FilledButton(
            onPressed: () {
              _copy(context, '${answer['code']}');
              Navigator.pop(context);
            },
            child: const Text('Copier'),
          ),
        ],
      ),
    );
  } on AuthFailure {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Action refusée. Réessayez.')),
      );
    }
  }
}
