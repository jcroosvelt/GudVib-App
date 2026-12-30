import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'device_people.dart';

/// Maps come from OpenStreetMap, which asks each application to name itself
/// and to credit its contributors.
const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const mapPackage = 'com.gudvib.app';
const mapCredit = '© OpenStreetMap';
const mapZoom = 15;

const _tile = 256;

/// Where [place] falls on the map of the world, in pixels, at [zoom].
(double, double) pixelOf(Place place, int zoom) {
  final world = _tile * (1 << zoom);
  final sine = math.sin(place.latitude * math.pi / 180).clamp(-0.9999, 0.9999);
  return (
    (place.longitude + 180) / 360 * world,
    (0.5 - math.log((1 + sine) / (1 - sine)) / (4 * math.pi)) * world,
  );
}

/// A small picture of the map around [place], with a mark on it, to travel
/// inside the message: the person who receives it then asks no map server
/// anything. Null when the map cannot be had.
Future<Uint8List?> mapPicture(
  Place place,
  http.Client client, {
  int width = 460,
  int height = 230,
}) async {
  final (x, y) = pixelOf(place, mapZoom);
  final left = (x - width / 2).floor();
  final top = (y - height / 2).floor();
  final count = 1 << mapZoom;
  final picture = img.Image(width: width, height: height);
  try {
    for (var row = top ~/ _tile; row <= (top + height - 1) ~/ _tile; row++) {
      for (
        var column = (left / _tile).floor();
        column <= (left + width - 1) ~/ _tile;
        column++
      ) {
        if (row < 0 || row >= count) continue;
        final url = tileUrl
            .replaceFirst('{z}', '$mapZoom')
            // The world goes round.
            .replaceFirst('{x}', '${column % count}')
            .replaceFirst('{y}', '$row');
        final answer = await client
            .get(
              Uri.parse(url),
              headers: {'user-agent': 'GudVib ($mapPackage)'},
            )
            .timeout(const Duration(seconds: 8));
        if (answer.statusCode != 200) return null;
        final tile = img.decodePng(answer.bodyBytes);
        if (tile == null) return null;
        img.compositeImage(
          picture,
          tile,
          dstX: column * _tile - left,
          dstY: row * _tile - top,
          // Said outright: left to itself, a tile is squeezed to fit.
          dstW: _tile,
          dstH: _tile,
        );
      }
    }
  } on Exception {
    return null;
  }
  final centre = (x: (x - left).round(), y: (y - top).round());
  for (final (radius, color) in [
    (15, img.ColorRgb8(255, 255, 255)),
    (11, img.ColorRgb8(11, 68, 230)),
    (4, img.ColorRgb8(255, 255, 255)),
  ]) {
    img.fillCircle(
      picture,
      x: centre.x,
      y: centre.y,
      radius: radius,
      color: color,
      antialias: true,
    );
  }
  return img.encodeJpg(picture, quality: 70);
}
