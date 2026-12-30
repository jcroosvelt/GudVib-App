import '../../../core/crypto/mls_client.dart';
import '../../../core/network/connection.dart';
import '../../../core/storage/blob_store.dart';
import '../../auth/data/session_store.dart';
import '../../keys/device_keys.dart';
import '../../media/data/gallery_keeper.dart';
import '../../settings/preferences.dart';
import 'messaging.dart';

/// The messaging of an account, set up the same whether the application is
/// open or delivering while closed.
Messaging messagingFor({
  required DeviceKeys keys,
  required MlsClient mls,
  required Preferences Function() preferences,
  required Future<bool> Function() sendsReadReceipts,
}) {
  final messaging = Messaging(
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
  return messaging
    ..mayFetch = (ref) async {
      final rules = preferences().downloadsOn(await currentNetwork());
      return rules?.allows(ref) ?? false;
    }
    ..onFetched = (group, ref) => keepInGallery(
      ref,
      group ? preferences().saveGroups : preferences().saveChats,
      () => messaging.mediaBytes(ref),
    );
}
