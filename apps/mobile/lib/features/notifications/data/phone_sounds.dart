import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

/// An audio file of the phone.
class PhoneSound {
  const PhoneSound(this.id, this.title, this.seconds);

  /// The number the phone gives it.
  final int id;
  final String title;
  final int seconds;
}

/// The audio files of the phone, MP3 among them.
class PhoneSounds {
  const PhoneSounds();

  /// The newest first; null when the phone refuses to show them.
  Future<List<PhoneSound>?> all() async {
    final asked = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.audio,
          mediaLocation: false,
        ),
      ),
    );
    if (!asked.hasAccess) return null;
    final everything = (await PhotoManager.getAssetPathList(
      type: RequestType.audio,
      onlyAll: true,
      filterOption: FilterOptionGroup(
        orders: [const OrderOption()],
        // A file the phone has not analysed yet has no length: shown too.
        audioOption: const FilterOption(
          durationConstraint: DurationConstraint(allowNullable: true),
        ),
      ),
    )).firstOrNull;
    if (everything == null) return const [];
    final count = await everything.assetCountAsync;
    return [
      for (final file in await everything.getAssetListRange(
        start: 0,
        end: count,
      ))
        if (int.tryParse(file.id) case final id?)
          PhoneSound(id, await file.titleAsync, file.duration),
    ];
  }

  Future<void> openSettings() => PhotoManager.openSetting();
}

/// Null where the application cannot list them: only Android rings with them.
final phoneSoundsProvider = Provider<PhoneSounds?>(
  (ref) =>
      !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          !const bool.fromEnvironment('FLUTTER_TEST')
      ? const PhoneSounds()
      : null,
);
