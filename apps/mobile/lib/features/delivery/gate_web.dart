// A browser runs nothing once its page is closed: there is nothing to share.

/// Work asked of the open application. False while messages still wait.
Future<bool> Function()? deliverFromApp;

Future<void> claimForApp() async {}

Future<bool> runAsJob(
  Future<bool> Function(bool Function() mustStop) work,
) async => false;
