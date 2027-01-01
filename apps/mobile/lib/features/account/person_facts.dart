// What anyone's profile says of them: whether it is liked, and what they chose
// to show. The same on the conversation's profile and on a found person's.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/info_parts.dart';
import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';
import 'account_repository.dart';
import 'failure_message.dart';
import 'personal_details.dart' show situationName;

final personProvider = FutureProvider.autoDispose.family<Person?, String>(
  (ref, username) => ref.watch(accountRepositoryProvider).person(username),
  retry: (_, _) => null,
);

/// How many people like my own profile.
final myLikesProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(accountRepositoryProvider).myLikes(),
  retry: (_, _) => null,
);

const _like = LinearGradient(colors: [Color(0xFFFF4D6D), Color(0xFFB5179E)]);

/// The heart of a profile, with how many gave theirs.
class LikePill extends StatelessWidget {
  const LikePill({
    required this.count,
    required this.liked,
    this.onTap,
    super.key,
  });

  final int count;
  final bool liked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ink = liked ? Colors.white : scheme.onSurface;
    return Center(
      child: Semantics(
        button: onTap != null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            gradient: liked ? _like : null,
            color: liked ? null : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              if (liked)
                const BoxShadow(
                  color: Color(0x55FF4D6D),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    AnimatedScale(
                      scale: liked ? 1.2 : 1,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        liked ? Icons.favorite : Icons.favorite_border,
                        color: liked ? Colors.white : const Color(0xFFFF4D6D),
                      ),
                    ),
                    Text(
                      l10n.likeCount(count),
                      style: TextStyle(color: ink, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PersonFacts extends ConsumerStatefulWidget {
  const PersonFacts(this.username, {super.key});

  final String username;

  @override
  ConsumerState<PersonFacts> createState() => _PersonFactsState();
}

class _PersonFactsState extends ConsumerState<PersonFacts> {
  /// What was just touched, shown before the server has answered.
  bool? _liked;

  Future<void> _toggle(Person person) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final wanted = !(_liked ?? person.liked);
    setState(() => _liked = wanted);
    try {
      await ref
          .read(accountRepositoryProvider)
          .like(person.username, liked: wanted);
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _liked = !wanted);
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final person = ref.watch(personProvider(widget.username)).value;
    if (person == null) return const SizedBox.shrink();
    final liked = _liked ?? person.liked;
    final count = person.likes + (liked ? 1 : 0) - (person.liked ? 1 : 0);
    final shown = person.details;
    final birth = DateTime.tryParse(shown.birthDate);
    final about = [
      (Icons.badge_outlined, l10n.firstName, shown.firstName),
      (Icons.badge_outlined, l10n.lastName, shown.lastName),
      (
        Icons.cake_outlined,
        l10n.birthDate,
        birth == null
            ? ''
            : MaterialLocalizations.of(context).formatFullDate(birth),
      ),
      (Icons.mail_outline, l10n.email, shown.contactEmail),
      (Icons.location_on_outlined, l10n.city, shown.city),
      (
        Icons.favorite_outline,
        l10n.situation,
        shown.situation.isEmpty ? '' : situationName(l10n, shown.situation),
      ),
    ].where((row) => row.$3.isNotEmpty).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: Spacing.m),
        LikePill(
          count: count,
          liked: liked,
          onTap: () => unawaited(_toggle(person)),
        ),
        if (about.isNotEmpty)
          InfoCard(
            title: l10n.theirInfo,
            children: [
              for (final (icon, label, value) in about)
                ListTile(
                  leading: Icon(icon),
                  title: Text(value),
                  subtitle: Text(label),
                ),
            ],
          ),
      ],
    );
  }
}
