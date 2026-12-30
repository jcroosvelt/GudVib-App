import 'dart:io';

import 'package:flutter/services.dart';

const _channel = EventChannel('gudvib/proximity');

/// One stream for all who listen: the sensor stops with the last of them.
final Stream<bool> _near = _channel.receiveBroadcastStream().map(
  (value) => value == true,
);

Stream<bool> proximity() => Platform.isAndroid ? _near : const Stream.empty();
