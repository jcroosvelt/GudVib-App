import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';

String failureMessage(AppLocalizations l10n, AuthFailureReason reason) =>
    switch (reason) {
      AuthFailureReason.offline => l10n.serverOffline,
      AuthFailureReason.usernameTaken => l10n.usernameTaken,
      AuthFailureReason.tooManyRequests => l10n.errorTooSoon,
      _ => l10n.serverError,
    };
