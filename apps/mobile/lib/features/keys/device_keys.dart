import '../../core/crypto/crypto_engine.dart';
import '../../core/crypto/mls_client.dart';
import '../../core/storage/blob_store.dart';
import '../auth/data/remote_auth_repository.dart';
import '../auth/data/session_store.dart';

/// Below this many unused key packages, more are published.
const _refillBelow = 10;
const _stock = 25;

/// The server has this device's public keys, but the private ones are gone.
class DeviceKeysLost implements Exception {
  const DeviceKeysLost();
}

/// Keeps this device's public keys available, so that others can start an
/// encrypted conversation with it. Private keys never leave the device.
class DeviceKeys {
  DeviceKeys({
    required this.session,
    required this.engine,
    required this.store,
    this.blobs,
  });

  final RemoteAuthRepository session;
  final CryptoEngine engine;
  final SessionStore store;
  final BlobStore? blobs;

  Future<MlsClient?>? _publishing;
  MlsClient? _client;

  /// The encryption state of this device, once its public keys are online.
  /// Null if it has none, and cannot make one.
  Future<MlsClient?> ensurePublished() =>
      _publishing ??= _publish().whenComplete(() => _publishing = null);

  String _identityKey(String device) => 'gudvib.identity.$device';

  /// The same state, without asking the server: what was received stays
  /// readable without a network. Null until it was published once from here.
  Future<MlsClient?> local() async {
    final device = await session.deviceId();
    if (device == null) return null;
    final identity = await store.read(_identityKey(device));
    if (identity == null) return null;
    final mls = _clientFor(identity);
    return await mls.exists ? mls : null;
  }

  MlsClient _clientFor(String identity) => _client?.identity == identity
      ? _client!
      : _client = MlsClient(
          engine: engine,
          store: store,
          identity: identity,
          blobs: blobs,
        );

  Future<MlsClient?> _publish() async {
    final api = session.client;
    final status = await session.authorised(
      (token) => api.getJson('me/device/keys', token: token),
    );
    final identity = status['identity'];
    if (identity is! String) return null;
    final published = status['published'] == true;
    final available = status['available'] as int? ?? 0;
    final hasLastResort = status['hasLastResort'] == true;
    final mls = _clientFor(identity);
    if (!await mls.exists) {
      // The server never lets a device change its key: without the private
      // one, this device needs a new registration.
      if (published) throw const DeviceKeysLost();
      await mls.create();
    }
    final device = await session.deviceId();
    if (device != null) await store.write(_identityKey(device), identity);
    if (published && hasLastResort && available >= _refillBelow) return mls;
    final made = await mls.run({
      'op': 'keyPackages',
      'count': available < _stock ? _stock - available : 0,
      'lastResort': !hasLastResort,
    });
    await session.authorised(
      (token) => api.putJson(
        'me/device/keys',
        token: token,
        body: {
          'identityKey': made['signatureKey'],
          'keyPackages': made['keyPackages'],
          'lastResort': ?made['lastResort'],
        },
      ),
    );
    return mls;
  }
}
