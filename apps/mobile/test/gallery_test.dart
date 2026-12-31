import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/media/data/gallery.dart';
import 'package:gudvib/features/media/presentation/gallery_screen.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

class _Item implements GalleryItem {
  _Item(this.name);

  final String name;

  @override
  String get id => name;

  @override
  int? get seconds => null;

  @override
  Future<Uint8List?> thumbnail() async => null;

  @override
  Future<XFile?> file() async => null;

  @override
  Future<XFile?> picture(int maxSide, {int quality = 90}) async => null;
}

class _Source implements GallerySource {
  final camera = _Item('camera');

  @override
  Future<bool> allow() async => true;

  @override
  Future<List<GalleryItem>> page(
    int page, {
    bool photosOnly = false,
    String? album,
  }) async => page > 0 ? [] : [album == 'cam' ? camera : _Item('autre')];

  @override
  Future<List<GalleryAlbum>> albums({bool photosOnly = false}) async => [
    const GalleryAlbum(id: 'cam', name: 'Camera', count: 12),
  ];

  @override
  Future<void> openSettings() async {}
}

void main() {
  testWidgets('a picture is chosen from an album of the phone', (tester) async {
    final source = _Source();
    GalleryItem? chosen;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => chosen = await Navigator.push(
              context,
              MaterialPageRoute<GalleryItem>(
                builder: (_) => GalleryScreen(source),
              ),
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Photo'));
    await tester.pumpAndSettle();
    expect(chosen, same(source.camera));
    expect(find.text('ouvrir'), findsOneWidget);
  });

  testWidgets('several pictures are chosen and sent together', (tester) async {
    Object? chosen;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => chosen = await Navigator.push(
              context,
              MaterialPageRoute<Object>(
                builder: (_) => GalleryScreen(_Source(), multiple: true),
              ),
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    // A long press starts the choice; it goes on in an album.
    await tester.longPress(find.bySemanticsLabel('Photo'));
    await tester.pumpAndSettle();
    expect(find.text('Envoyer (1)'), findsOneWidget);
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Envoyer (2)'));
    await tester.pumpAndSettle();
    expect(
      [for (final item in chosen! as List<GalleryItem>) item.id],
      ['autre', 'camera'],
    );
  });
}
