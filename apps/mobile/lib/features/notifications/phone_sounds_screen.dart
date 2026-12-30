import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../calls/data/call_tone.dart';
import 'data/phone_sounds.dart';

/// Picks one audio file of the phone: a touch plays it, the button keeps it.
/// Pops the file, or null.
class PhoneSoundsScreen extends ConsumerStatefulWidget {
  const PhoneSoundsScreen({required this.ringtone, super.key});

  /// Heard as a ringtone rather than as a message.
  final bool ringtone;

  @override
  ConsumerState<PhoneSoundsScreen> createState() => _PhoneSoundsState();
}

class _PhoneSoundsState extends ConsumerState<PhoneSoundsScreen> {
  late Future<List<PhoneSound>?> _found = _read();
  var _query = '';

  Future<List<PhoneSound>?> _read() async =>
      ref.read(phoneSoundsProvider)?.all();

  void _play(PhoneSound sound) {
    final tone = ownSound + sound.id;
    (widget.ringtone ? previewRingtone(tone) : playMessageTone(tone)).ignore();
  }

  @override
  void dispose() {
    // Nothing keeps playing once the page is left.
    previewRingtone(0).ignore();
    super.dispose();
  }

  static String _length(int seconds) =>
      '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      title: Text(l10n.phoneSounds),
      body: FutureBuilder(
        future: _found,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = snapshot.data;
          if (all == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.l),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.phoneSoundsRefused, textAlign: TextAlign.center),
                    const SizedBox(height: Spacing.m),
                    FilledButton(
                      onPressed: () async {
                        await ref.read(phoneSoundsProvider)?.openSettings();
                        if (mounted) setState(() => _found = _read());
                      },
                      child: Text(l10n.openSettings),
                    ),
                  ],
                ),
              ),
            );
          }
          final shown = [
            for (final sound in all)
              if (sound.title.toLowerCase().contains(_query)) sound,
          ];
          return ListView(
            padding: const EdgeInsets.only(bottom: Spacing.l),
            children: [
              if (all.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(Spacing.m),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l10n.search,
                    ),
                    onChanged: (typed) =>
                        setState(() => _query = typed.trim().toLowerCase()),
                  ),
                ),
              if (all.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(Spacing.xl),
                  child: Text(
                    l10n.phoneSoundsNone,
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final sound in shown)
                ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: Text(
                    sound.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(_length(sound.seconds)),
                  onTap: () => _play(sound),
                  trailing: FilledButton.tonal(
                    onPressed: () => Navigator.pop(context, sound),
                    child: Text(l10n.choose),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
