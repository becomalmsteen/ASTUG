import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart';
import 'package:flutter_map_tile_caching/flutter_map_tile_caching.dart';
import 'package:http/io_client.dart';
import 'package:latlong2/latlong.dart';

import 'fmtc_bootstrap.dart';

/// Mapa base OSM com cache FMTC e, opcionalmente, camada de GPS atual.
class AstugMap extends StatefulWidget {
  const AstugMap({
    super.key,
    required this.initialCenter,
    this.initialZoom = 14,
    this.showMyLocation = false,
    this.extraLayers = const [],
    this.onMapReady,
  });

  final LatLng initialCenter;
  final double initialZoom;
  final bool showMyLocation;
  final List<Widget> extraLayers;
  final void Function(MapController controller)? onMapReady;

  @override
  State<AstugMap> createState() => _AstugMapState();
}

class _AstugMapState extends State<AstugMap> {
  late final MapController _controller = MapController();
  late final IOClient _httpClient = IOClient(HttpClient()..userAgent = null);
  late final FMTCTileProvider _tileProvider = FMTCTileProvider(
    stores: {kFmtcStoreName: BrowseStoreStrategy.readUpdateCreate},
    loadingStrategy: BrowseLoadingStrategy.cacheFirst,
    httpClient: _httpClient,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onMapReady?.call(_controller);
    });
  }

  @override
  void didUpdateWidget(covariant AstugMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oc = oldWidget.initialCenter;
    final nc = widget.initialCenter;
    const eps = 1e-8;
    if ((oc.latitude - nc.latitude).abs() > eps ||
        (oc.longitude - nc.longitude).abs() > eps) {
      final z = _controller.camera.zoom;
      _controller.move(nc, z);
    }
  }

  @override
  void dispose() {
    _httpClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: widget.initialCenter,
        initialZoom: widget.initialZoom,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: kOsmUrlTemplate,
          userAgentPackageName: 'br.astug.astug',
          tileProvider: _tileProvider,
        ),
        ...widget.extraLayers,
        if (widget.showMyLocation)
          CurrentLocationLayer(
            alignPositionOnUpdate: AlignOnUpdate.once,
          ),
      ],
    );
  }
}
