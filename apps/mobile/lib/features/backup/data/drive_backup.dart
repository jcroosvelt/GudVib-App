// The sealed copy kept in the person's Google Drive, in the folder reserved to
// GudVib (`appDataFolder`): the app sees none of their other files.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../../auth/data/auth_repository.dart';
import '../../auth/data/google_token_source.dart';
import 'backup_service.dart';

const driveScope = 'https://www.googleapis.com/auth/drive.appdata';

/// Behind an interface so tests need no device.
abstract interface class DriveAccess {
  /// An access token; null when the person has to be asked and `ask` is false.
  Future<String?> token({bool ask = false});

  /// Drops a token Google no longer takes.
  Future<void> forget(String token);
}

class GoogleDriveAccess implements DriveAccess {
  @override
  Future<String?> token({bool ask = false}) async {
    try {
      await initialiseGoogle();
      final client = GoogleSignIn.instance.authorizationClient;
      final granted =
          await client.authorizationForScopes([driveScope]) ??
          (ask ? await client.authorizeScopes([driveScope]) : null);
      return granted?.accessToken;
    } on GoogleSignInException {
      if (ask) throw const BackupError(BackupProblem.denied);
      return null;
    }
  }

  @override
  Future<void> forget(String token) => GoogleSignIn.instance.authorizationClient
      .clearAuthorizationToken(accessToken: token);
}

class DriveBackupRemote implements BackupRemote {
  DriveBackupRemote(this.access, String account, {http.Client? client})
    : _name = 'gudvib-sauvegarde-$account.bin',
      _http = client ?? http.Client();

  final DriveAccess access;
  final http.Client _http;

  /// One file per GudVib account.
  final String _name;

  static const _host = 'www.googleapis.com';

  @override
  int get maxBytes => 50 * 1024 * 1024;

  @override
  Future<bool> ready() async => await access.token() != null;

  @override
  Future<void> allow() async {
    if (await access.token(ask: true) == null) {
      throw const BackupError(BackupProblem.denied);
    }
  }

  /// Sends with the current token, and once more with a new one if refused.
  Future<http.Response> _send(
    String method,
    Uri url, {
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    for (var attempt = 0; ; attempt++) {
      final token = await access.token();
      if (token == null) throw const BackupError(BackupProblem.denied);
      final request = http.Request(method, url)
        ..headers.addAll(headers)
        ..headers['authorization'] = 'Bearer $token';
      if (body != null) request.bodyBytes = body;
      final http.Response response;
      try {
        response = await http.Response.fromStream(
          await _http.send(request).timeout(const Duration(minutes: 2)),
        );
      } on Exception {
        throw AuthFailure(AuthFailureReason.offline);
      }
      if (response.statusCode == 401 && attempt == 0) {
        await access.forget(token);
        continue;
      }
      // A file already gone is what removing asks for.
      if (response.statusCode >= 300 &&
          !(method == 'DELETE' && response.statusCode == 404)) {
        debugPrint('Google Drive: ${response.statusCode}');
        throw const BackupError(BackupProblem.unavailable);
      }
      return response;
    }
  }

  /// Newest first; more than one only if two devices wrote at once.
  Future<List<({String id, DateTime? at})>> _files() async {
    final response = await _send(
      'GET',
      Uri.https(_host, '/drive/v3/files', {
        'spaces': 'appDataFolder',
        'q': "name = '$_name'",
        'orderBy': 'modifiedTime desc',
        'fields': 'files(id,modifiedTime)',
      }),
    );
    final files =
        (jsonDecode(response.body) as Map<String, Object?>)['files'] as List? ??
        const [];
    return [
      for (final file in files.cast<Map<String, Object?>>())
        (
          id: file['id']! as String,
          at: DateTime.tryParse('${file['modifiedTime']}')?.toLocal(),
        ),
    ];
  }

  @override
  Future<({Uint8List? payload, DateTime? at})> read() async {
    final files = await _files();
    if (files.isEmpty) return (payload: null, at: null);
    final response = await _send(
      'GET',
      Uri.https(_host, '/drive/v3/files/${files.first.id}', {'alt': 'media'}),
    );
    return (payload: response.bodyBytes, at: files.first.at);
  }

  /// Resumable upload: the only one Google takes above 5 MB.
  @override
  Future<void> write(Uint8List payload) async {
    final files = await _files();
    final path = files.isEmpty
        ? '/upload/drive/v3/files'
        : '/upload/drive/v3/files/${files.first.id}';
    final session = await _send(
      files.isEmpty ? 'POST' : 'PATCH',
      Uri.https(_host, path, {'uploadType': 'resumable'}),
      headers: {'content-type': 'application/json; charset=utf-8'},
      body: utf8.encode(
        jsonEncode({
          if (files.isEmpty) ...{
            'name': _name,
            'parents': ['appDataFolder'],
          },
        }),
      ),
    );
    final location = Uri.tryParse(session.headers['location'] ?? '');
    // The token only ever goes to Google.
    if (location == null || location.host != _host) {
      throw const BackupError(BackupProblem.unavailable);
    }
    await _send(
      'PUT',
      location,
      headers: {'content-type': 'application/octet-stream'},
      body: payload,
    );
  }

  @override
  Future<void> remove() async {
    for (final file in await _files()) {
      await _send('DELETE', Uri.https(_host, '/drive/v3/files/${file.id}'));
    }
  }
}
