import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'link_text.dart';

/// What a link leads to. The sender's device makes it and it travels inside
/// the encrypted message: who receives it asks nothing of the site.
class LinkPreview {
  const LinkPreview({
    required this.url,
    required this.title,
    this.description = '',
    this.image = '',
  });

  final String url;
  final String title;
  final String description;

  /// Small JPEG in base64, or empty.
  final String image;

  Uint8List? get imageBytes {
    if (image.isEmpty) return null;
    try {
      return base64.decode(image);
    } on FormatException {
      return null;
    }
  }

  Map<String, Object?> toJson() => {
    'url': url,
    'title': title,
    if (description.isNotEmpty) 'description': description,
    if (image.isNotEmpty) 'image': image,
  };

  /// Null for anything that is not a preview within bounds.
  static LinkPreview? fromJson(Object? json) {
    if (json case {'url': final String url, 'title': final String title}) {
      final description = json['description'];
      final image = json['image'];
      final uri = Uri.tryParse(url);
      if (uri == null ||
          (uri.scheme != 'https' && uri.scheme != 'http') ||
          url.length > 2000 ||
          title.isEmpty ||
          title.length > 200) {
        return null;
      }
      return LinkPreview(
        url: url,
        title: title,
        description: description is String && description.length <= 300
            ? description
            : '',
        image: image is String && image.length <= _maxImage ? image : '',
      );
    }
    return null;
  }
}

const _maxImage = 60000;
const _maxPage = 600000;
const _maxPicture = 3000000;

/// Reads a secure page, never more than [limit] bytes of it.
Future<Uint8List?> _read(http.Client client, Uri uri, int limit) async {
  if (uri.scheme != 'https' || !uri.host.contains('.')) return null;
  final response = await client.send(http.Request('GET', uri));
  if (response.statusCode != 200) return null;
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in response.stream) {
    bytes.add(chunk);
    if (bytes.length >= limit) break;
  }
  return bytes.takeBytes();
}

String _clean(String text, int max) {
  final plain = text
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll(RegExp('&#0?39;|&apos;|&#x27;'), '’')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return plain.length <= max ? plain : '${plain.substring(0, max - 1)}…';
}

/// The value of a `<meta property="name" content="…">`, in either order.
String _meta(String html, String name) {
  for (final tag in RegExp(
    r'<meta\b[^>]*>',
    caseSensitive: false,
  ).allMatches(html)) {
    final attributes = tag[0]!;
    if (!RegExp(
      '(?:property|name)\\s*=\\s*["\']$name["\']',
      caseSensitive: false,
    ).hasMatch(attributes)) {
      continue;
    }
    final content = RegExp(
      r'''content\s*=\s*(?:"([^"]*)"|'([^']*)')''',
      caseSensitive: false,
    ).firstMatch(attributes);
    if (content != null) return content[1] ?? content[2] ?? '';
  }
  return '';
}

/// What a page says about itself.
({String title, String description, String image}) readPage(String html) {
  var title = _meta(html, 'og:title');
  if (title.isEmpty) {
    title =
        RegExp(
          r'<title[^>]*>([^<]*)</title>',
          caseSensitive: false,
        ).firstMatch(html)?[1] ??
        '';
  }
  var description = _meta(html, 'og:description');
  if (description.isEmpty) description = _meta(html, 'description');
  return (
    title: _clean(title, 200),
    description: _clean(description, 300),
    image: _meta(html, 'og:image').replaceAll('&amp;', '&'),
  );
}

/// The picture made small, or nothing.
String _small(Uint8List bytes) {
  try {
    final picture = img.decodeImage(bytes);
    if (picture == null) return '';
    final small = img.encodeJpg(
      picture.width > 320 ? img.copyResize(picture, width: 320) : picture,
      quality: 70,
    );
    final text = base64.encode(small);
    return text.length <= _maxImage ? text : '';
  } catch (_) {
    return '';
  }
}

/// The preview of the first link of [text], or null. Never throws: a message
/// is sent with or without it.
Future<LinkPreview?> previewFor(String text, {http.Client? client}) async {
  final link = findLinks(text).firstOrNull?.$3;
  if (link == null) return null;
  final uri = link.scheme == 'http' ? link.replace(scheme: 'https') : link;
  final web = client ?? http.Client();
  try {
    Future<LinkPreview?> read() async {
      final page = await _read(web, uri, _maxPage);
      if (page == null) return null;
      final said = readPage(utf8.decode(page, allowMalformed: true));
      if (said.title.isEmpty) return null;
      var picture = '';
      if (said.image.isNotEmpty) {
        try {
          final bytes = await _read(web, uri.resolve(said.image), _maxPicture);
          if (bytes != null) picture = _small(bytes);
        } on Exception {
          // The preview does without its picture.
        }
      }
      return LinkPreview(
        url: '$link',
        title: said.title,
        description: said.description,
        image: picture,
      );
    }

    return await read().timeout(const Duration(seconds: 5));
  } catch (_) {
    return null;
  } finally {
    if (client == null) web.close();
  }
}
