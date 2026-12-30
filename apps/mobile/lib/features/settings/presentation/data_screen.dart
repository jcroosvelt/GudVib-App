import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/network/net_client_web.dart'
    if (dart.library.io) '../../../core/network/net_client_io.dart';
import '../../../core/storage/raw_blobs_io.dart'
    if (dart.library.js_interop) '../../../core/storage/raw_blobs_web.dart';
import '../../../l10n/app_localizations.dart';
import '../../chats/chats_controller.dart';
import '../data/media_rules.dart';
import '../preferences.dart';
import 'network_screens.dart';
import 'settings_widgets.dart';
import 'storage_screen.dart';

/// What the application keeps and downloads.
class DataScreen extends ConsumerStatefulWidget {
  const DataScreen({super.key});

  @override
  ConsumerState<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends ConsumerState<DataScreen> {
  late Future<int?> _space = _spaceUsed();
  late Future<(int, int)> _usage = keepUsage();

  /// The folder of the memory card, when media are kept there.
  String? _card;
  var _moving = false;

  @override
  void initState() {
    super.initState();
    _where();
  }

  Future<void> _where() async {
    try {
      final folder = await mediaFolder();
      if (mounted) setState(() => _card = folder);
    } on MissingPluginException {
      // No files here.
    }
  }

  Future<int?> _spaceUsed() async {
    final sizes = await ref.read(chatsProvider).messaging?.sizes();
    return sizes?.values.fold<int>(
      0,
      (a, s) => a + s.messages + s.voices + s.media,
    );
  }

  void _set(Preferences Function(Preferences) change) => ref
      .read(preferencesProvider.notifier)
      .change(change(ref.read(preferencesProvider)));

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (!mounted) return;
    setState(() {
      _space = _spaceUsed();
      _usage = keepUsage();
    });
  }

  Future<T?> _choose<T>(
    String title,
    Map<T, String> choices,
    T current, {
    String? hint,
  }) => showDialog<T>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(title),
      children: [
        if (hint != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(hint),
          ),
        for (final MapEntry(:key, :value) in choices.entries)
          ListTile(
            title: Text(value),
            trailing: key == current ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, key),
          ),
      ],
    ),
  );

  Future<void> _choosePlace() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String? card;
    try {
      card = await cardFolder();
    } on MissingPluginException {
      card = null;
    }
    if (!mounted) return;
    if (card == null && _card == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.noCard)));
      return;
    }
    final chosen = await _choose<bool>(
      l10n.mediaPlace,
      {false: l10n.placePhone, true: l10n.placeCard},
      _card != null,
      hint: l10n.mediaPlaceHint,
    );
    if (chosen == null || chosen == (_card != null) || !mounted) return;
    setState(() => _moving = true);
    messenger.showSnackBar(SnackBar(content: Text(l10n.mediaMoving)));
    await moveMedia(chosen ? card : null);
    if (!mounted) return;
    setState(() {
      _moving = false;
      _card = chosen ? card : null;
    });
  }

  String _summary(MediaRules rules, {required bool documents}) {
    final l10n = AppLocalizations.of(context);
    if (!rules.on) return l10n.ruleOff;
    final kinds = [
      if (rules.photos) l10n.rulePhotos,
      if (rules.videos) l10n.ruleVideos,
      if (documents && rules.files) l10n.ruleFiles,
    ];
    if (kinds.isEmpty) return l10n.ruleNothing;
    final limited = rules.videos || (documents && rules.files);
    return '${kinds.join(', ')}'
        '${limited ? ' (${l10n.sizeMb(rules.maxMb)})' : ''}';
  }

  Widget _rule(
    String label,
    MediaRules rules,
    Preferences Function(Preferences, MediaRules) put, {
    bool documents = true,
  }) => CardRow(
    label,
    hint: _summary(rules, documents: documents),
    on: rules.on,
    onChanged: (on) => _set((p) => put(p, rules.copyWith(on: on))),
    onTap: () => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _RulesSheet(
        label,
        rules,
        documents: documents,
        onChanged: (next) => _set((p) => put(p, next)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(preferencesProvider);
    final savers = {
      CallSaver.never: l10n.saverNever,
      CallSaver.roaming: l10n.saverRoaming,
      CallSaver.mobile: l10n.saverMobile,
      CallSaver.always: l10n.saverAlways,
    };
    final keep = {
      0: l10n.keepAlways,
      30: l10n.keepDays(30),
      90: l10n.keepDays(90),
      365: l10n.keepDays(365),
    };
    return SectionPage(
      title: l10n.dataStorage,
      children: [
        SettingsCard(
          title: l10n.dataNetworkSpace,
          children: [
            FutureBuilder(
              future: _space,
              builder: (context, snapshot) => CardRow(
                l10n.spaceUsed,
                icon: Icons.donut_large,
                iconColor: const Color(0xFF2F6FE4),
                value: snapshot.data == null
                    ? null
                    : readableSize(snapshot.data!),
                onTap: () => _open(const StorageUsageScreen()),
              ),
            ),
            FutureBuilder(
              future: _usage,
              builder: (context, snapshot) => CardRow(
                l10n.dataUsed,
                icon: Icons.bar_chart,
                iconColor: const Color(0xFF2EAD4B),
                value: snapshot.data == null
                    ? null
                    : readableSize(snapshot.data!.$1 + snapshot.data!.$2),
                onTap: () => _open(const NetworkUsageScreen()),
              ),
            ),
            if (!kIsWeb)
              CardRow(
                l10n.mediaPlace,
                icon: Icons.sd_card,
                iconColor: const Color(0xFFE8941A),
                value: _card == null ? l10n.placePhone : l10n.placeCard,
                onTap: _moving ? null : _choosePlace,
              ),
          ],
        ),
        SettingsCard(
          title: l10n.autoDownloadTitle,
          note: l10n.autoDownloadHint,
          children: [
            _rule(
              l10n.onMobile,
              prefs.autoMobile,
              (p, r) => p.copyWith(autoMobile: r),
            ),
            _rule(
              l10n.onWifi,
              prefs.autoWifi,
              (p, r) => p.copyWith(autoWifi: r),
            ),
            _rule(
              l10n.onRoaming,
              prefs.autoRoaming,
              (p, r) => p.copyWith(autoRoaming: r),
            ),
            CardRow(
              l10n.autoDownloadReset,
              danger: true,
              onTap: () => _set(
                (p) => p.copyWith(
                  autoMobile: mobileDownloads,
                  autoWifi: wifiDownloads,
                  autoRoaming: roamingDownloads,
                ),
              ),
            ),
          ],
        ),
        if (!kIsWeb)
          SettingsCard(
            title: l10n.galleryTitle,
            note: l10n.galleryHint,
            children: [
              _rule(
                l10n.tabChats,
                prefs.saveChats,
                (p, r) => p.copyWith(saveChats: r),
                documents: false,
              ),
              _rule(
                l10n.tabGroups,
                prefs.saveGroups,
                (p, r) => p.copyWith(saveGroups: r),
                documents: false,
              ),
              _rule(
                l10n.channels,
                prefs.saveChannels,
                (p, r) => p.copyWith(saveChannels: r),
                documents: false,
              ),
            ],
          ),
        SettingsCard(
          children: [
            CardRow(
              l10n.streamTitle,
              hint: l10n.streamHint,
              on: prefs.streamVideos,
              onChanged: (on) => _set((p) => p.copyWith(streamVideos: on)),
            ),
            CardRow(
              l10n.callsData,
              value: savers[prefs.callSaver],
              onTap: () async {
                final saver = await _choose(
                  l10n.callsData,
                  savers,
                  prefs.callSaver,
                  hint: l10n.saverHint,
                );
                if (saver != null) _set((p) => p.copyWith(callSaver: saver));
              },
            ),
          ],
        ),
        SettingsCard(
          children: [
            CardRow(
              l10n.chatBackup,
              hint: l10n.transferChatsHint,
              icon: Icons.cloud_upload_outlined,
              onTap: () => context.push(Routes.backup),
            ),
            CardRow(
              l10n.keepVoices,
              hint: keep[prefs.keepVoiceDays] ?? l10n.keepAlways,
              icon: Icons.mic_none,
              onTap: () async {
                final days = await _choose(
                  l10n.keepVoices,
                  keep,
                  prefs.keepVoiceDays,
                  hint: l10n.keepVoicesHint,
                );
                if (days != null) {
                  _set((p) => p.copyWith(keepVoiceDays: days));
                }
              },
            ),
            if (canUseProxy)
              CardRow(
                l10n.proxy,
                icon: Icons.vpn_lock_outlined,
                onTap: () => _open(const ProxyScreen()),
              ),
          ],
        ),
      ],
    );
  }
}

/// Which kinds, and how big, for one of the automatic choices.
class _RulesSheet extends StatefulWidget {
  const _RulesSheet(
    this.title,
    this.rules, {
    required this.documents,
    required this.onChanged,
  });

  final String title;
  final MediaRules rules;

  /// Documents are downloaded, never put in the gallery.
  final bool documents;
  final ValueChanged<MediaRules> onChanged;

  @override
  State<_RulesSheet> createState() => _RulesSheetState();
}

class _RulesSheetState extends State<_RulesSheet> {
  late var _rules = widget.rules;

  void _set(MediaRules next) {
    setState(() => _rules = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final (label, value, change) in [
              (
                l10n.rulePhotos,
                _rules.photos,
                (v) => _rules.copyWith(photos: v),
              ),
              (
                l10n.ruleVideos,
                _rules.videos,
                (v) => _rules.copyWith(videos: v),
              ),
              if (widget.documents)
                (
                  l10n.ruleFiles,
                  _rules.files,
                  (v) => _rules.copyWith(files: v),
                ),
            ])
              CheckboxListTile(
                title: Text(label),
                value: value,
                // Choosing a kind turns the whole choice on.
                onChanged: (v) => _set(change(v!).copyWith(on: true)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text(widget.documents ? l10n.ruleMax : l10n.ruleMaxVideo),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final size in mediaSizes)
                    ChoiceChip(
                      label: Text(l10n.sizeMb(size)),
                      selected: _rules.maxMb == size,
                      onSelected: (_) => _set(_rules.copyWith(maxMb: size)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
