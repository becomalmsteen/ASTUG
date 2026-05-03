import 'package:flutter_map_tile_caching/flutter_map_tile_caching.dart';

const String kFmtcStoreName = 'astug_osm';
const String kOsmUrlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Inicializa ObjectBox/FMTC e garante store OSM com template de tiles.
Future<void> bootstrapFmtc() async {
  await FMTCObjectBoxBackend().initialise();
  final stores = await FMTCRoot.stats.storesAvailable;
  final exists = stores.any((s) => s.storeName == kFmtcStoreName);
  if (!exists) {
    await FMTCStore(kFmtcStoreName).manage.create();
    await FMTCStore(kFmtcStoreName).metadata.set(
          key: 'urlTemplate',
          value: kOsmUrlTemplate,
        );
  }
}
