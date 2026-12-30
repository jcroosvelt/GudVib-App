import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/data/media_rules.dart';

const _channel = MethodChannel('gudvib/device');

/// Wi-Fi, mobile data, roaming or nothing. Where the phone cannot be asked
/// (delivering while closed), mobile data: the careful answer.
Future<NetworkKind> currentNetwork() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return NetworkKind.wifi;
  }
  try {
    final name = await _channel.invokeMethod<String>('network');
    return NetworkKind.values.asNameMap()[name] ?? NetworkKind.mobile;
  } on MissingPluginException {
    return NetworkKind.mobile;
  } on PlatformException {
    return NetworkKind.mobile;
  }
}

final networkProvider = Provider<Future<NetworkKind> Function()>(
  (ref) => currentNetwork,
);
