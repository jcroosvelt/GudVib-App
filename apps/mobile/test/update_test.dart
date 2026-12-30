import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/admin/admin_releases.dart';
import 'package:gudvib/features/admin/admin_repository.dart';
import 'package:gudvib/features/admin/apk_file.dart';
import 'package:gudvib/features/admin/github_releases.dart';
import 'package:gudvib/features/update/app_update.dart';
import 'package:gudvib/features/update/update_button.dart';
import 'package:gudvib/features/update/update_installer.dart';
import 'package:gudvib/features/update/update_installer_io.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _Installer implements UpdateInstaller {
  var permitted = false;
  final installed = <String>[];

  @override
  Future<bool> allowed() async => permitted;

  @override
  Future<void> allow() async => permitted = true;

  @override
  Future<void> install({
    required String url,
    required int size,
    required String sha256,
    required void Function(UpdateStep step, double done) progress,
    required void Function() failed,
  }) async {
    installed.add(url);
    progress(UpdateStep.installing, 1);
  }
}

class _Admin implements AdminRepository {
  final sent = <String>[];

  @override
  Future<bool> isAdmin() async => true;

  @override
  Future<Json> read(String path, [Map<String, String>? query]) async => {
    'items': <Object?>[],
  };

  @override
  Future<Json> send(String method, String path, [Json? body]) async {
    sent.add('$method $path ${body?['tag']}');
    return {};
  }

  @override
  Future<List<Announcement>> announcements() async => const [];
}

void main() {
  testWidgets('choose the file, publish: sent, announced, old ones gone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    final admin = _Admin();
    final asked = <String>[];
    String? kept;
    final client = MockClient.streaming((request, body) async {
      asked.add('${request.method} ${request.url.host}');
      await body.drain<void>();
      final answer = request.method == 'GET'
          ? <Object>[]
          : {
              'id': 3,
              'upload_url': 'https://uploads.github.com/repos/o/r/releases/3/assets{?name}',
            };
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(answer))),
        request.method == 'DELETE' ? 204 : 200,
      );
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(admin),
          httpClientProvider.overrideWithValue(client),
          releaseKeyProvider.overrideWithValue((
            read: () async => kept,
            write: (String? key) async => kept = key,
          )),
          apkPickerProvider.overrideWithValue(
            () async => ApkFile(
              version: '1.1.2',
              build: 6,
              length: 3,
              open: () => Stream.value([1, 2, 3]),
            ),
          ),
        ],
        child: const MaterialApp(home: AdminReleasesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    // Nothing to publish before a file is chosen.
    await tester.tap(find.text('Publier la version'));
    await tester.pumpAndSettle();
    expect(asked, isEmpty);
    await tester.tap(find.text('Choisir un fichier'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GudVib 1.1.2'), findsOneWidget);
    // The first time, the key is asked, whatever was copied around it.
    await tester.tap(find.text('Publier la version'));
    // The bar behind the question never stops moving.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final key = 'github_pat_${'b2' * 20}';
    await tester.enterText(find.byType(TextField).last, ' "$key" ');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(kept, key);
    expect(admin.sent, ['POST releases v1.1.2-6']);
    expect(asked, contains('POST uploads.github.com'));
    expect(find.text('GudVib 1.1.2 est publiée.'), findsOneWidget);
  });

  testWidgets('one button, under the message that announces it', (
    tester,
  ) async {
    final installer = _Installer();
    const release = AppRelease(
      version: '1.1.2',
      build: 6,
      size: 40 * 1024 * 1024,
      sha256: 'ab',
      url: 'https://github.com/x.apk',
      postId: 'p1',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          availableUpdateProvider.overrideWith((ref) async => release),
          updateInstallerProvider.overrideWithValue(installer),
        ],
        child: const MaterialApp(
          locale: Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Column(children: [UpdateButton('p1'), UpdateButton('p0')]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Mettre à jour'), findsOneWidget);
    // The first time, Android is asked to let GudVib install.
    await tester.tap(find.textContaining('Mettre à jour · 40 Mo'));
    await tester.pumpAndSettle();
    expect(installer.installed, isEmpty);
    await tester.tap(find.textContaining('Mettre à jour · 40 Mo'));
    await tester.pump();
    await tester.pump();
    expect(installer.installed, ['https://github.com/x.apk']);
    expect(find.text('Installation…'), findsOneWidget);
  });

  test('a release is used only when it can be checked', () {
    final json = {
      'version': '1.1.2',
      'build': 6,
      'size': 4,
      'sha256': 'ab',
      'url': 'https://github.com/x.apk',
      'postId': 'p1',
    };
    expect(AppRelease.fromJson(json)?.postId, 'p1');
    expect(AppRelease.fromJson(null), isNull);
    expect(AppRelease.fromJson({...json, 'url': 'http://x.apk'}), isNull);
    expect(AppRelease.fromJson({...json, 'size': 0}), isNull);
  });

  test('the file is kept only when it is the announced one', () async {
    final folder = Directory.systemTemp.createTempSync('gudvib');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/update.apk');
    final bytes = List.generate(1000, (i) => i % 251);
    final digest = await Sha256().hash(bytes);
    final sha256 = [
      for (final b in digest.bytes) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    final done = <double>[];
    Future<bool> fetch({int size = 1000, String? expected}) => receive(
      Stream.fromIterable([bytes.sublist(0, 400), bytes.sublist(400)]),
      file,
      size: size,
      sha256: expected ?? sha256,
      progress: done.add,
    );

    expect(await fetch(), isTrue);
    expect(file.lengthSync(), 1000);
    expect(done, [0.4, 1.0]);
    expect(await fetch(expected: '0' * 64), isFalse);
    expect(await fetch(size: 999), isFalse);
    expect(await fetch(size: 1001), isFalse);
  });

  test('a pasted key is found whatever surrounds it', () {
    final key = 'github_pat_${'A1' * 20}';
    expect(githubKey('  "$key" \n'), key);
    expect(githubKey('GITHUB_TOKEN=$key'), key);
    expect(githubKey('mon mot de passe'), isNull);
  });

  test('a new version is uploaded whole, then replaces the others', () async {
    final asked = <String>[];
    final releases = [
      {
        'id': 1,
        'tag_name': 'v1.1.1-5',
        'assets': [
          {'name': 'GudVib-1.1.1-5.apk'},
        ],
      },
      {'id': 2, 'tag_name': 'notes', 'assets': <Object>[]},
    ];
    var received = 0;
    final client = MockClient.streaming((request, body) async {
      final to = '${request.method} ${request.url.host}${request.url.path}';
      asked.add(to);
      expect(request.headers['authorization'], 'Bearer k');
      final bytes = await body.toBytes();
      Object answer = {};
      if (request.url.host == 'uploads.github.com') {
        received = bytes.length;
      } else if (request.method == 'GET') {
        answer = releases;
      } else if (request.method == 'POST') {
        answer = {
          'id': 9,
          'upload_url':
              'https://uploads.github.com/repos/o/r/releases/9/assets{?name}',
        };
      }
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(answer))),
        request.method == 'DELETE' ? 204 : 200,
      );
    });
    final github = GitHubReleases(client, 'k');
    final done = <double>[];
    final tag = await github.upload(
      version: '1.1.2',
      build: 6,
      bytes: Stream.fromIterable([
        [1, 2],
        [3, 4],
      ]),
      length: 4,
      progress: done.add,
    );
    expect(tag, 'v1.1.2-6');
    expect(received, 4);
    expect(done, [0.5, 1.0]);
    // Shown to everyone only once whole.
    expect(
      asked.last,
      endsWith('PATCH api.github.com/repos/jcroosvelt/GudVib-App/releases/9'),
    );
    asked.clear();
    await github.keepOnly(tag);
    expect(
      asked.where((a) => a.startsWith('DELETE')).map((a) => a.split('/').last),
      ['1', 'v1.1.1-5'],
    );
  });
}
