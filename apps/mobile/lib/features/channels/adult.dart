import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../account/account_repository.dart';
import '../account/personal_details.dart';
import '../auth/data/auth_repository.dart';
import '../account/failure_message.dart';

/// Eighteen years or more on [today].
bool isAdultBirth(DateTime birth, DateTime today) =>
    !birth.isAfter(DateTime(today.year - 18, today.month, today.day));

/// Whether this account says it is 18 or more. Asks for the date of birth when
/// it is not known yet: it is what the person says, nobody checks it.
Future<bool> ensureAdult(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final account = ref.read(accountRepositoryProvider);
  try {
    final details = await account.details();
    var birth = DateTime.tryParse(details.birthDate);
    if (birth == null) {
      if (!context.mounted) return false;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(l10n.adultOnly),
          content: Text(l10n.adultAskBirth),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(l10n.adultGiveBirth),
            ),
          ],
        ),
      );
      if (accepted != true || !context.mounted) return false;
      final now = DateTime.now();
      birth = await showDatePicker(
        context: context,
        initialDate: DateTime(now.year - 20),
        firstDate: DateTime(1901),
        lastDate: now,
        initialDatePickerMode: DatePickerMode.year,
        helpText: l10n.birthDate,
      );
      if (birth == null || !context.mounted) return false;
      await account.saveDetails(details.copyWith(birthDate: isoDay(birth)));
      if (!context.mounted) return false;
      ref.invalidate(detailsProvider);
    }
    if (isAdultBirth(birth, DateTime.now())) return true;
    messenger.showSnackBar(SnackBar(content: Text(l10n.adultRefused)));
    return false;
  } on AuthFailure catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(failureMessage(l10n, error.reason))),
    );
    return false;
  }
}

/// What stands before an adult place: nothing of it shows until one enters.
class AdultWarning extends StatelessWidget {
  const AdultWarning({required this.onEnter, super.key});

  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.error, width: 4),
              ),
              child: Text(
                '18+',
                style: TextStyle(
                  color: scheme.error,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: Spacing.l),
            Text(
              l10n.adultWarningTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: Spacing.s),
            Text(
              l10n.adultWarningText,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: Spacing.l),
            FilledButton(onPressed: onEnter, child: Text(l10n.adultEnter)),
            TextButton(
              onPressed: () => Navigator.maybePop(context),
              child: Text(l10n.adultBack),
            ),
          ],
        ),
      ),
    );
  }
}

/// A picture or a video of an adult place: blurred until touched.
class Veiled extends StatefulWidget {
  const Veiled({required this.child, this.on = true, super.key});

  final bool on;
  final Widget child;

  @override
  State<Veiled> createState() => _VeiledState();
}

class _VeiledState extends State<Veiled> {
  var _seen = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.on || _seen) return widget.child;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l10n.tapToReveal,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _seen = true),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            children: [
              ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 28,
                  sigmaY: 28,
                  tileMode: TileMode.clamp,
                ),
                child: IgnorePointer(
                  child: ExcludeSemantics(child: widget.child),
                ),
              ),
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black38,
                  child: Center(
                    // Shrinks to fit a small picture.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(Spacing.s),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.visibility_off_outlined,
                              color: Colors.white,
                            ),
                            Text(
                              l10n.tapToReveal,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
