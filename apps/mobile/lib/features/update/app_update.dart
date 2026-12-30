// A newer version of the application, announced by the team: fetched, checked
// against what the server says of it, then handed to Android to install.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../auth/auth_controller.dart';
import '../auth/data/remote_auth_repository.dart';
import 'update_installer.dart';

class AppRelease {
  const AppRelease({
    required this.version,
    required this.build,
    required this.size,
    required this.sha256,
    required this.url,
    this.postId,
  });

  /// Null when what the server says cannot be used.
  static AppRelease? fromJson(Object? json) {
    if (json
        case {
          'version': final String version,
          'build': final int build,
          'size': final int size,
          'sha256': final String sha256,
          'url': final String url,
        }
        when size > 0 && Uri.tryParse(url)?.scheme == 'https') {
      return AppRelease(
        version: version,
        build: build,
        size: size,
        sha256: sha256,
        url: url,
        postId: json['postId'] as String?,
      );
    }
    return null;
  }

  final String version;
  final int build;
  final int size;
  final String sha256;
  final String url;

  /// The team's message that carries the button.
  final String? postId;
}

/// Android's version code of the application that is running.
final installedBuildProvider = FutureProvider<int>(
  (ref) async =>
      int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0,
);

/// The version on offer, only when it is newer than this one.
final availableUpdateProvider = FutureProvider.autoDispose<AppRelease?>((
  ref,
) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  final session = ref.watch(authRepositoryProvider);
  if (session is! RemoteAuthRepository) return null;
  final body = await session.authorised(
    (token) => session.client.getJson('app/release', token: token),
  );
  final release = AppRelease.fromJson(body['release']);
  if (release == null) return null;
  final installed = await ref.watch(installedBuildProvider.future);
  return installed > 0 && release.build > installed ? release : null;
}, retry: (_, _) => null);

final updateInstallerProvider = Provider<UpdateInstaller>(
  (ref) => platformUpdateInstaller(),
);
