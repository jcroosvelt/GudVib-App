// The files of the application, in the releases of its repository. The key
// stays on the administrator's phone and is sent to GitHub alone.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

const _repository = 'jcroosvelt/GudVib-App';

/// The key within what was pasted: quotes, spaces or `NAME=` do no harm.
/// Null when there is none.
String? githubKey(String pasted) =>
    RegExp(r'(github_pat_[A-Za-z0-9_]{20,}|ghp_[A-Za-z0-9]{30,})')
        .firstMatch(pasted)?[0];

class GitHubFailure implements Exception {
  GitHubFailure([this.status]);

  /// Null when GitHub did not answer.
  final int? status;

  /// The key is wrong, expired, or may not write.
  bool get refused => status == 401 || status == 403 || status == 404;
}

class GitHubReleases {
  GitHubReleases(this._client, this._key);

  final http.Client _client;
  final String _key;

  Uri _api(String path) =>
      Uri.parse('https://api.github.com/repos/$_repository/$path');

  Map<String, String> get _headers => {
    'accept': 'application/vnd.github+json',
    'authorization': 'Bearer $_key',
    'user-agent': 'gudvib-app',
  };

  Future<Object?> _answer(http.BaseRequest request, Duration limit) async {
    request.headers.addAll(_headers);
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(limit),
      ).timeout(limit);
    } on TimeoutException {
      throw GitHubFailure();
    } on http.ClientException {
      throw GitHubFailure();
    }
    if (response.statusCode >= 300) throw GitHubFailure(response.statusCode);
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }

  Future<Object?> _send(String method, String path, [Object? body]) {
    final request = http.Request(method, _api(path));
    if (body != null) request.body = jsonEncode(body);
    return _answer(request, const Duration(seconds: 30));
  }

  Future<List<Map<String, Object?>>> _releases() async =>
      (await _send('GET', 'releases?per_page=100') as List? ?? const [])
          .cast<Map<String, Object?>>();

  /// Writes a draft and takes it back: the only way to know the key may write.
  Future<void> verify() async {
    final draft = await _send('POST', 'releases', {
      'tag_name': 'verification-cle',
      'draft': true,
    }) as Map;
    await _send('DELETE', 'releases/${draft['id']}');
  }

  /// Sends the file, shown to nobody until it is whole. Returns its tag.
  Future<String> upload({
    required String version,
    required int build,
    required Stream<List<int>> bytes,
    required int length,
    required void Function(double done) progress,
  }) async {
    final tag = 'v$version-$build';
    // What an earlier attempt left behind.
    for (final release in await _releases()) {
      if (release['tag_name'] == tag) await _delete(release);
    }
    final release = await _send('POST', 'releases', {
      'tag_name': tag,
      'name': 'GudVib $version',
      'draft': true,
    }) as Map;
    final address = Uri.parse('${release['upload_url']}'.split('{').first);
    // The key goes to GitHub and nowhere else.
    if (address.scheme != 'https' || address.host != 'uploads.github.com') {
      throw GitHubFailure();
    }
    var sent = 0;
    final request =
        _Upload(
            address.replace(
              queryParameters: {'name': 'GudVib-$version-$build.apk'},
            ),
            bytes.map((chunk) {
              sent += chunk.length;
              progress(sent / length);
              return chunk;
            }),
          )
          ..contentLength = length
          ..headers['content-type'] = 'application/vnd.android.package-archive';
    // Forty megabytes on a slow network take minutes.
    await _answer(request, const Duration(minutes: 30));
    await _send('PATCH', 'releases/${release['id']}', {
      'draft': false,
      'make_latest': 'true',
    });
    return tag;
  }

  /// Takes back one version, or every version but one.
  Future<void> remove(String tag) async {
    for (final release in await _releases()) {
      if (release['tag_name'] == tag) await _delete(release);
    }
  }

  Future<void> keepOnly(String tag) async {
    for (final release in await _releases()) {
      final ours = (release['assets'] as List? ?? const []).any(
        (asset) => '${(asset as Map)['name']}'.toLowerCase().endsWith('.apk'),
      );
      if (release['tag_name'] != tag && ours) await _delete(release);
    }
  }

  Future<void> _delete(Map<String, Object?> release) async {
    await _send('DELETE', 'releases/${release['id']}');
    try {
      await _send('DELETE', 'git/refs/tags/${release['tag_name']}');
    } on GitHubFailure {
      // A draft has no tag yet.
    }
  }
}

class _Upload extends http.BaseRequest {
  _Upload(Uri url, this._bytes) : super('POST', url);

  final Stream<List<int>> _bytes;

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(_bytes);
  }
}
