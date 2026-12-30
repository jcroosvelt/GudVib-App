import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/people/data/device_people.dart';
import 'package:gudvib/features/people/data/map_tiles.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

void main() {
  test('the picture of a place is all map, with its mark', () async {
    final tile = img.Image(width: 256, height: 256);
    img.fill(tile, color: img.ColorRgb8(200, 120, 40));
    final client = MockClient(
      (_) async => http.Response.bytes(img.encodePng(tile), 200),
    );
    final bytes = await mapPicture(const Place(18.5425, -72.3386), client);
    final picture = img.decodeJpg(bytes!)!;
    expect((picture.width, picture.height), (460, 230));
    // No gap between the tiles, anywhere but under the mark.
    for (var y = 0; y < picture.height; y += 3) {
      for (var x = 0; x < picture.width; x += 3) {
        if ((x - 230).abs() < 20 && (y - 115).abs() < 20) continue;
        expect(picture.getPixel(x, y).r, greaterThan(150), reason: '$x,$y');
      }
    }
    final centre = picture.getPixel(230, 115);
    expect(centre.b, greaterThan(200));
  });

  test('no picture without the map', () async {
    final client = MockClient((_) async => http.Response('', 403));
    expect(await mapPicture(const Place(0, 0), client), isNull);
  });
}
