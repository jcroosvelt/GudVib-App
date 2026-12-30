import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/update/app_update.dart';
import 'package:gudvib/features/update/update_button.dart';
import 'package:gudvib/features/update/update_installer.dart';
import 'package:gudvib/features/update/update_installer_io.dart';
import 'package:gudvib/l10n/app_localizations.dart';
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

void main() {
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
}
