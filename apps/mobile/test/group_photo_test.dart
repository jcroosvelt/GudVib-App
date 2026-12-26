import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/groups/presentation/group_photo.dart';
import 'package:image/image.dart' as img;

void main() {
  test('a group picture becomes a small square without its details', () {
    final large = img.Image(width: 900, height: 600);
    for (final pixel in large) {
      pixel.setRgb(pixel.x % 256, pixel.y % 256, (pixel.x * pixel.y) % 256);
    }
    large.exif.imageIfd['Software'] = 'camera';
    final photo = squarePhoto(img.encodePng(large))!;
    final result = img.decodeJpg(base64.decode(photo))!;
    expect((result.width, result.height), (320, 320));
    expect(result.exif.imageIfd.hasSoftware, isFalse);
    expect(photo.length, lessThan(maxGroupPhoto));
    expect(squarePhoto(utf8.encode('not a picture')), isNull);
  });
}
