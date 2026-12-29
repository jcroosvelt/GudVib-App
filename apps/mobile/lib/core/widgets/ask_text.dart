import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// One text to type or correct in a small window. Null when given up.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required int maxLength,
  String initial = '',
  int maxLines = 1,
}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          maxLength: maxLength,
          minLines: 1,
          maxLines: maxLines,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (text) => value = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, value.trim()),
            child: Text(l10n.editMessage),
          ),
        ],
      );
    },
  );
}
