// Reading a video while it downloads. Its blocks are encrypted one by one, so
// any part of it can be fetched, checked and read on its own. The player gets
// them from an address that only answers on this device.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'media_cipher.dart';
import 'media_source.dart';

class MediaStreamServer {
  MediaStreamServer._(this._source, this._server, this._path);

  static Future<MediaStreamServer> start(MediaSource source) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    // Another application of the phone cannot guess it.
    final random = Random.secure();
    final path =
        '/${base64Url.encode(List.generate(24, (_) => random.nextInt(256)))}';
    final stream = MediaStreamServer._(source, server, path);
    server.listen(stream._answer);
    return stream;
  }

  final MediaSource _source;
  final HttpServer _server;
  final String _path;

  late final _sealed = Uint8List(sealedSize(_source.size));
  final _have = <int>{};
  final _coming = <int, Future<void>>{};
  var _kept = false;
  var _closed = false;

  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}$_path');

  int get _blocks => (_source.size / mediaBlockBytes).ceil();

  /// One block in clear, fetched once and checked every time it is opened.
  Future<Uint8List> _block(int index) async {
    const stride = mediaBlockBytes + mediaTagBytes;
    final start = index * stride;
    final end = min(start + stride, _sealed.length);
    if (!_have.contains(index)) {
      await (_coming[index] ??= () async {
        try {
          final bytes = await _source.fetch(start, end);
          if (bytes.length != end - start) throw const HttpException('short');
          _sealed.setAll(start, bytes);
          _have.add(index);
        } finally {
          unawaited(_coming.remove(index));
        }
      }());
    }
    final clear = await openBlock(
      Uint8List.sublistView(_sealed, start, end),
      _source.key,
      index,
      last: index == _blocks - 1,
    );
    if (clear == null) {
      _have.remove(index);
      throw const HttpException('altered');
    }
    if (!_kept && _have.length == _blocks) {
      _kept = true;
      unawaited(_source.keep(_sealed));
    }
    return clear;
  }

  Future<void> _answer(HttpRequest request) async {
    final response = request.response;
    try {
      if (request.uri.path != _path) {
        response.statusCode = HttpStatus.notFound;
        return await response.close();
      }
      final size = _source.size;
      var first = 0;
      var last = size - 1;
      final range = RegExp(r'^bytes=(\d*)-(\d*)$')
          .firstMatch(request.headers.value(HttpHeaders.rangeHeader) ?? '');
      if (range != null) {
        final from = int.tryParse(range[1]!);
        final to = int.tryParse(range[2]!);
        if (from != null) {
          first = from;
          if (to != null) last = min(to, size - 1);
        } else if (to != null) {
          first = max(0, size - to);
        }
        if (first > last) {
          response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          response.headers.set(HttpHeaders.contentRangeHeader, 'bytes */$size');
          return await response.close();
        }
        response.statusCode = HttpStatus.partialContent;
        response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $first-$last/$size',
        );
      }
      response.headers
        ..set(HttpHeaders.contentTypeHeader, _source.mime)
        ..set(HttpHeaders.acceptRangesHeader, 'bytes');
      response.contentLength = last - first + 1;
      if (request.method == 'HEAD') return await response.close();
      for (var at = first; at <= last && !_closed;) {
        final index = at ~/ mediaBlockBytes;
        final block = await _block(index);
        final start = at - index * mediaBlockBytes;
        final end = min(block.length, last + 1 - index * mediaBlockBytes);
        response.add(Uint8List.sublistView(block, start, end));
        await response.flush();
        at += end - start;
      }
      await response.close();
    } catch (_) {
      // The player left, or a block could not be had: the answer is cut.
      // Fewer bytes than announced: the connection is dropped at once.
      response.deadline = Duration.zero;
    }
  }

  Future<void> close() {
    _closed = true;
    return _server.close(force: true);
  }
}
