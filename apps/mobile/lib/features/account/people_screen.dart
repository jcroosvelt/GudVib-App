import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../search/unified_search.dart';

/// The search opened by the button at the top.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      title: Text(l10n.searchTitle),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: TextField(
              inputFormatters: [LengthLimitingTextInputFormatter(100)],
              autofocus: true,
              autocorrect: false,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                labelText: l10n.searchPeople,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          UnifiedSearch(query: _query),
        ],
      ),
    );
  }
}
