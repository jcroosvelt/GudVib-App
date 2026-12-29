import '../../l10n/app_localizations.dart';
import '../auth/data/auth_repository.dart';

/// A failure around a photo or a video.
String mediaFailureMessage(AppLocalizations l10n, AuthFailure failure) =>
    switch (failure.status) {
      413 => l10n.mediaTooLarge,
      503 => l10n.mediaOff,
      _ => failureMessage(l10n, failure.reason),
    };

String failureMessage(AppLocalizations l10n, AuthFailureReason reason) =>
    switch (reason) {
      AuthFailureReason.offline => l10n.serverOffline,
      AuthFailureReason.usernameTaken => l10n.usernameTaken,
      AuthFailureReason.tooManyRequests => l10n.errorTooSoon,
      AuthFailureReason.signupsClosed => l10n.signupsClosed,
      AuthFailureReason.accountSuspended => l10n.accountSuspended,
      AuthFailureReason.closedByTeam => l10n.closedByTeam,
      _ => l10n.serverError,
    };
