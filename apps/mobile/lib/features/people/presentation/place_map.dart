import 'dart:async';
import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/network/api_client.dart';
import '../../../l10n/app_localizations.dart';
import '../data/device_people.dart';
import '../data/map_tiles.dart';
import '../../../core/widgets/brand_scaffold.dart';

LatLng _point(Place place) => LatLng(place.latitude, place.longitude);

/// The map itself, through the same road as the rest of the application, so
/// that the proxy applies and the data is counted.
class _Map extends ConsumerWidget {
  const _Map({
    required this.centre,
    this.controller,
    this.onMoved,
    this.markers = const [],
  });

  final Place centre;
  final MapController? controller;

  /// Told where the middle of the map is after the person moves it.
  final ValueChanged<Place>? onMoved;
  final List<Marker> markers;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FlutterMap(
    mapController: controller,
    options: MapOptions(
      initialCenter: _point(centre),
      initialZoom: mapZoom.toDouble() + 1,
      minZoom: 3,
      maxZoom: 19,
      interactionOptions: const InteractionOptions(
        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
      ),
      onPositionChanged: (camera, hasGesture) {
        if (hasGesture) {
          onMoved?.call(Place(camera.center.latitude, camera.center.longitude));
        }
      },
    ),
    children: [
      TileLayer(
        urlTemplate: tileUrl,
        userAgentPackageName: mapPackage,
        tileProvider: NetworkTileProvider(
          httpClient: ref.watch(httpClientProvider),
          silenceExceptions: true,
        ),
      ),
      MarkerLayer(markers: markers),
      const Align(
        alignment: Alignment.bottomRight,
        child: ColoredBox(
          color: Color(0xCCFFFFFF),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              mapCredit,
              style: TextStyle(fontSize: 11, color: Color(0xFF333333)),
            ),
          ),
        ),
      ),
    ],
  );
}

/// The pin, its point resting on the spot.
class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) => const FractionalTranslation(
    translation: Offset(0, -0.5),
    child: Icon(Icons.location_on, size: 46, color: Color(0xFFD92D20)),
  );
}

/// Shows where the phone is, lets the point be adjusted, and returns it only
/// once sending is confirmed.
class PlacePicker extends ConsumerStatefulWidget {
  const PlacePicker(this.phone, {super.key});

  final DevicePeople phone;

  static Future<Place?> open(BuildContext context, DevicePeople phone) =>
      Navigator.of(
        context,
        rootNavigator: true,
      ).push<Place>(MaterialPageRoute(builder: (_) => PlacePicker(phone)));

  @override
  ConsumerState<PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends ConsumerState<PlacePicker> {
  final _controller = MapController();

  /// Where the phone is, then where the person moved the pin.
  Place? _mine;
  Place? _chosen;
  Fix? _fix;
  var _sending = false;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    final fix = await widget.phone.position(precise: true);
    if (!mounted) return;
    setState(() {
      _fix = fix;
      if (fix is Found) {
        _mine = fix.place;
        _chosen = fix.place;
      }
    });
  }

  void _recentre() {
    final mine = _mine!;
    _controller.move(_point(mine), _controller.camera.zoom);
    setState(() => _chosen = mine);
  }

  Future<void> _send() async {
    final place = _chosen!;
    setState(() => _sending = true);
    final picture = await mapPicture(place, ref.read(httpClientProvider));
    if (!mounted) return;
    Navigator.pop(
      context,
      Place(
        place.latitude,
        place.longitude,
        thumb: picture == null ? null : base64.encode(picture),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final chosen = _chosen;
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.position),
      body: chosen == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.l),
                child: switch (_fix) {
                  Refused() => Text(l10n.positionRefused),
                  SwitchedOff() => Text(l10n.positionOff),
                  NoFix() => Text(l10n.positionUnknown),
                  _ => const CircularProgressIndicator(),
                },
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _Map(
                        centre: _mine!,
                        controller: _controller,
                        onMoved: (place) => setState(() => _chosen = place),
                      ),
                      const IgnorePointer(child: _Pin()),
                      Positioned(
                        right: 12,
                        top: 12,
                        child: FloatingActionButton.small(
                          tooltip: l10n.positionMine,
                          onPressed: _recentre,
                          child: const Icon(Icons.my_location),
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(Spacing.m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Spacing.s,
                      children: [
                        Text(
                          l10n.positionAdjust,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(chosen.coordinates),
                        FilledButton.icon(
                          onPressed: _sending ? null : _send,
                          icon: const Icon(Icons.send),
                          label: Text(l10n.positionSend),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// A position received, on the map.
class PlaceViewer extends StatelessWidget {
  const PlaceViewer(this.place, {super.key});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.position),
      body: Column(
        children: [
          Expanded(
            child: _Map(
              centre: place,
              markers: [
                Marker(
                  point: _point(place),
                  width: 46,
                  height: 46,
                  // Centred on the point, then raised so that its tip touches.
                  child: const _Pin(),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Spacing.s,
                children: [
                  Text(place.coordinates),
                  FilledButton.icon(
                    onPressed: () => unawaited(
                      launchUrl(
                        place.map,
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    icon: const Icon(Icons.directions),
                    label: Text(l10n.positionExternal),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A position in a conversation: its picture when the sender made one.
class PlaceCard extends StatelessWidget {
  const PlaceCard(this.place, {required this.mine, super.key});

  final Place place;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final color = mine ? scheme.onPrimary : scheme.onSurface;
    final picture = place.picture;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.position,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
        Text(
          l10n.positionMap,
          style: TextStyle(
            color: color,
            fontSize: 12,
            decoration: TextDecoration.underline,
            decorationColor: color,
          ),
        ),
      ],
    );
    return InkWell(
      onTap: () => Navigator.of(
        context,
        rootNavigator: true,
      ).push(MaterialPageRoute<void>(builder: (_) => PlaceViewer(place))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: picture == null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  Icon(Icons.location_on, size: 34, color: color),
                  Flexible(child: label),
                ],
              )
            : SizedBox(
                width: 230,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Image.memory(
                            picture,
                            width: 230,
                            height: 115,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => const SizedBox(
                              width: 230,
                              height: 115,
                              child: ColoredBox(color: Color(0xFFDDE3EC)),
                            ),
                          ),
                          const ColoredBox(
                            color: Color(0xCCFFFFFF),
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                mapCredit,
                                style: TextStyle(
                                  fontSize: 9,
                                  color: Color(0xFF333333),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    label,
                  ],
                ),
              ),
      ),
    );
  }
}
