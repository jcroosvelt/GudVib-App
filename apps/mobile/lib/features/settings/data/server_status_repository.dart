import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/network/api_client.dart';
import '../domain/server_status.dart';

final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

String get _platform => kIsWeb
    ? 'web'
    : defaultTargetPlatform == TargetPlatform.iOS
    ? 'ios'
    : 'android';

/// Asks GET /v1/meta/compatibility. No automatic retry: the screen offers one.
final serverStatusProvider = FutureProvider.autoDispose<ServerStatus>(
  retry: (_, _) => null,
  (ref) async {
    final api = ref.watch(apiClientProvider);
    if (api == null) return ServerStatus.notConfigured;
    final version = await ref.watch(appVersionProvider.future);
    final body = await api.getJson(
      'meta/compatibility',
      query: {'platform': _platform, 'version': version},
    );
    return switch (body) {
      {'supported': false} => ServerStatus.updateRequired,
      {'supported': true, 'updateAvailable': true} =>
        ServerStatus.updateAvailable,
      {'supported': true, 'updateAvailable': false} => ServerStatus.upToDate,
      _ => throw ApiFailure(200),
    };
  },
);
