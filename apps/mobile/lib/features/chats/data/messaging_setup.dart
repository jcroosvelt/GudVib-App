import '../../../core/crypto/mls_client.dart';
import '../../../core/storage/blob_store.dart';
import '../../auth/data/session_store.dart';
import '../../keys/device_keys.dart';
import '../../settings/preferences.dart';
import 'messaging.dart';

/// The messaging of an account, set up the same whether the application is
/// open or delivering while closed.
Messaging messagingFor({
  required DeviceKeys keys,
  required MlsClient mls,
  required Preferences Function() preferences,
  required Future<bool> Function() sendsReadReceipts,
}) => Messaging(
  session: keys.session,
  mls: mls,
  store: const SecureSessionStore(),
  blobs: deviceBlobs(const SecureSessionStore()),
  defaultTimer: () => preferences().ephemeral,
  allowsCapture: () => preferences().chatCapture,
  allowsStatusCapture: () => preferences().statusCapture,
  sendsReadReceipts: sendsReadReceipts,
  sendsGroupReceipts: () => preferences().groupReadReceipts,
  voiceDays: () => preferences().keepVoiceDays,
);
