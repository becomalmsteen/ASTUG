import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Envia posição GPS para `bus_positions` (ônibus 1).
class DriverLocationService {
  DriverLocationService(this._client);

  final SupabaseClient _client;
  StreamSubscription<Position>? _sub;

  Future<void> start({required String routeId}) async {
    await _sub?.cancel();
    final perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      await Geolocator.requestPermission();
    }
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;

    int busIndex = 1;
    try {
      final rd = await _client
          .from('route_drivers')
          .select('bus_index')
          .eq('user_id', uid)
          .eq('route_id', routeId)
          .maybeSingle();
      final bi = rd?['bus_index'] as num?;
      if (bi != null) busIndex = bi.toInt().clamp(1, 2);
    } catch (_) {}

    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      ),
    ).listen((pos) async {
      try {
        await _client.from('bus_positions').upsert({
          'route_id': routeId,
          'bus_index': busIndex,
          'driver_id': uid,
          'lat': pos.latitude,
          'lng': pos.longitude,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'route_id,bus_index');
      } catch (_) {
        /* rede */
      }
    });
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
