// The gallery inside the application, without a phone: its source is faked.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/media/data/gallery.dart';
import 'package:gudvib/features/media/presentation/gallery_screen.dart';
import 'package:gudvib/features/media/presentation/pick_picture.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

class _Item implements GalleryItem {
  _Item(this.seconds);

  @override
  final int? seconds;

  @override
  Future<Uint8List?> thumbnail() async => null;

  @override
  Future<XFile?> file() async => null;

  int? asked;

  @override
  Future<XFile?> picture(int maxSide, {int quality = 90}) async {
    asked = maxSide;
    return XFile.fromData(Uint8List.fromList([1, 2, 3]));
  }
}

class _Gallery implements GallerySource {
  _Gallery({this.allowed = true});

  final bool allowed;
  var settings = 0;
  bool? onlyPhotos;
  final items = [_Item(null), _Item(75)];

  @override
  Future<bool> allow() async => allowed;

  @override
  Future<List<GalleryItem>> page(int page, {bool photosOnly = false}) async {
    onlyPhotos = photosOnly;
    return page > 0
        ? []
        : [
            for (final item in items)
              if (!photosOnly || item.seconds == null) item,
          ];
  }

  @override
  Future<void> openSettings() async => settings++;
}

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('fr'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: home,
);

void main() {
  testWidgets('shows photos and videos, and gives the one touched', (
    tester,
  ) async {
    final gallery = _Gallery();
    GalleryItem? chosen;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => chosen = await Navigator.of(context).push(
              MaterialPageRoute<GalleryItem>(
                builder: (_) => GalleryScreen(gallery),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('▶ 1:15'), findsOneWidget);
    await tester.tap(find.text('▶ 1:15'));
    await tester.pumpAndSettle();
    expect(chosen, gallery.items[1]);
  });

  testWidgets('without access, offers the settings', (tester) async {
    final gallery = _Gallery(allowed: false);
    await tester.pumpWidget(_app(GalleryScreen(gallery)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ouvrir les réglages'));
    expect(gallery.settings, 1);
  });

  testWidgets('a profile photo or a wallpaper is chosen here, photos only', (
    tester,
  ) async {
    final gallery = _Gallery();
    XFile? chosen;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                chosen = await pickPicture(context, gallery, maxSide: 1600),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(GalleryScreen), findsOneWidget);
    expect(gallery.onlyPhotos, isTrue);
    expect(find.text('▶ 1:15'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Photo'));
    await tester.pumpAndSettle();
    expect(chosen, isNotNull);
    expect(gallery.items.first.asked, 1600);
  });
}
