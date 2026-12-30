import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../core/network/net_client_io.dart';
import 'update_installer.dart';

UpdateInstaller installer() => AndroidInstaller();

/// Writes what comes into [file] and says whether it is the announced one.
Future<bool> receive(
  Stream<List<int>> bytes,
  File file, {
  required int size,
  required String sha256,
  required void Function(double done) progress,
}) async {
  final hash = Sha256().toSync().newHashSink();
  final out = file.openWrite();
  var received = 0;
  try {
    await for (final chunk in bytes) {
      received += chunk.length;
      if (received > size) return false;
      hash.add(chunk);
      out.add(chunk);
      progress(received / size);
    }
  } finally {
    await out.close();
  }
  hash.close();
  final digest = hash.hashSync().bytes;
  final hex = [for (final b in digest) b.toRadixString(16).padLeft(2, '0')];
  return received == size && hex.join() == sha256;
}

class AndroidInstaller implements UpdateInstaller {
  static const _channel = MethodChannel('gudvib/update');

  @override
  Future<bool> allowed() async =>
      await _channel.invokeMethod<bool>('allowed') ?? false;

  @override
  Future<void> allow() => _channel.invokeMethod('allow');

  @override
  Future<void> install({
    required String url,
    required int size,
    required String sha256,
    required void Function(UpdateStep step, double done) progress,
    required void Function() failed,
  }) async {
    final file = File('${(await getTemporaryDirectory()).path}/update.apk');
    final client = platformClient();
    try {
      final response = await client.send(http.Request('GET', Uri.parse(url)));
      if (response.statusCode != 200) {
        throw HttpException('${response.statusCode}');
      }
      final sound = await receive(
        response.stream.timeout(const Duration(seconds: 60)),
        file,
        size: size,
        sha256: sha256,
        progress: (done) => progress(UpdateStep.downloading, done),
      );
      if (!sound) throw const FormatException('not the announced file');
      progress(UpdateStep.installing, 1);
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'failed') failed();
      });
      await _channel.invokeMethod('install', file.path);
    } finally {
      client.close();
      if (file.existsSync()) file.deleteSync();
    }
  }
}
