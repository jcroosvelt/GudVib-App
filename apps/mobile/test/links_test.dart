import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/browser/link_preview.dart';
import 'package:gudvib/features/browser/link_text.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('finds addresses without the punctuation around them', () {
    final links = findLinks(
      'Vois https://jcmultimedia.online/a?b=1, puis (www.example.com). Ok.',
    );
    expect(
      [for (final (_, _, uri) in links) '$uri'],
      ['https://jcmultimedia.online/a?b=1', 'https://www.example.com'],
    );
    expect(findLinks('rien ici : javascript:alert(1), a.b'), isEmpty);
  });

  test('makes a preview from the page, on the sender side', () async {
    final asked = <Uri>[];
    final client = MockClient((request) async {
      asked.add(request.url);
      return http.Response(
        '<head><title>Titre</title>'
        '<meta content="Une &amp; deux" property="og:description"></head>',
        200,
      );
    });
    final preview = await previewFor(
      'voir http://jcmultimedia.online',
      client: client,
    );
    // Asked securely, whatever was typed.
    expect(asked.single.scheme, 'https');
    expect(preview!.title, 'Titre');
    expect(preview.description, 'Une & deux');
    expect(await previewFor('sans lien', client: client), isNull);
    expect(LinkPreview.fromJson({'url': 'javascript:x', 'title': 'a'}), isNull);
  });
}
