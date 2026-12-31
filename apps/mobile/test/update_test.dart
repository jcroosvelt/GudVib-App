import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/config/app_config.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/admin/admin_releases.dart';
import 'package:gudvib/features/admin/admin_repository.dart';
import 'package:gudvib/features/admin/apk_file.dart';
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
    sent.add('$method $path ${body?['build'] ?? ''}'.trim());
    return path == 'releases'
        ? {'id': 'r9', 'uploadUrl': 'media/content/x'}
        : {};
  }

  @override
  Future<List<Announcement>> announcements() async => const [];
}

void main() {
  testWidgets('choose the file, publish: sent, then left to the robot', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    final admin = _Admin();
    var received = <int>[];
    final client = MockClient.streaming((request, body) async {
      expect(request.url.toString(), 'https://api.example/v1/media/content/x');
      received = await body.toBytes();
      return http.StreamedResponse(const Stream.empty(), 200);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(admin),
          apiBaseUrlProvider.overrideWithValue(
            Uri.parse('https://api.example'),
          ),
          httpClientProvider.overrideWithValue(client),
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
    expect(admin.sent, isEmpty);
    await tester.tap(find.text('Choisir un fichier'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GudVib 1.1.2'), findsOneWidget);
    await tester.tap(find.text('Publier la version'));
    await tester.pumpAndSettle();
    expect(received, [1, 2, 3]);
    expect(admin.sent, ['POST releases 6', 'POST releases/r9/submit']);
    expect(find.textContaining('Le robot GitHub'), findsOneWidget);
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
          latestReleaseProvider.overrideWith((ref) async => release),
          installedBuildProvider.overrideWith((ref) async => 5),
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

  testWidgets('a phone already up to date is told so', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          latestReleaseProvider.overrideWith(
            (ref) async => const AppRelease(
              version: '1.1.2',
              build: 6,
              size: 4,
              sha256: 'ab',
              url: 'https://github.com/x.apk',
              postId: 'p1',
            ),
          ),
          installedBuildProvider.overrideWith((ref) async => 6),
        ],
        child: const MaterialApp(
          locale: Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: UpdateButton('p1')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vous avez déjà cette version.'), findsOneWidget);
    expect(find.textContaining('Mettre à jour'), findsNothing);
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
}
