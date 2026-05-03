import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Resultado de um geocoding (busca de endereço).
class GeocodeHit {
  const GeocodeHit({
    required this.label,
    required this.point,
    this.region,
    this.country,
  });

  final String label;
  final LatLng point;
  final String? region;
  final String? country;
}

/// Traçado com métricas OpenRouteService (driving-car).
class OrsRouteResult {
  const OrsRouteResult({
    required this.points,
    required this.durationSeconds,
    required this.distanceMeters,
  });

  final List<LatLng> points;
  final int durationSeconds;
  final double distanceMeters;
}

/// Cliente OpenRouteService: geocoding + direções.
///
/// Requer `ORS_API_KEY` no `.env` ou `--dart-define=ORS_API_KEY=...`.
class RoutingService {
  RoutingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _base = 'https://api.openrouteservice.org';

  String? get _apiKey {
    final v = dotenv.env['ORS_API_KEY']?.trim();
    if (v != null && v.isNotEmpty) return v;
    const def = String.fromEnvironment('ORS_API_KEY', defaultValue: '');
    return def.isEmpty ? null : def;
  }

  bool get hasKey => _apiKey != null;

  Future<List<GeocodeHit>> search(String query, {LatLng? near}) async {
    final key = _apiKey;
    if (key == null) {
      throw StateError('ORS_API_KEY não configurada.');
    }
    if (query.trim().isEmpty) return const [];

    final params = <String, String>{
      'api_key': key,
      'text': query.trim(),
      'size': '7',
      'boundary.country': 'BR',
      'lang': 'pt',
    };
    if (near != null) {
      params['focus.point.lon'] = near.longitude.toString();
      params['focus.point.lat'] = near.latitude.toString();
    }
    final uri =
        Uri.parse('$_base/geocode/autocomplete').replace(queryParameters: params);
    final res = await _client.get(uri);
    if (res.statusCode >= 400) {
      throw StateError('Geocode ${res.statusCode}: ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final features = (data['features'] as List? ?? const []);
    final out = <GeocodeHit>[];
    for (final f in features) {
      final g = f as Map<String, dynamic>;
      final geom = g['geometry'] as Map<String, dynamic>?;
      final coords = geom?['coordinates'] as List?;
      if (coords == null || coords.length < 2) continue;
      final lon = (coords[0] as num).toDouble();
      final lat = (coords[1] as num).toDouble();
      final props = g['properties'] as Map<String, dynamic>? ?? const {};
      final label = props['label'] as String? ??
          props['name'] as String? ??
          '($lat,$lon)';
      out.add(
        GeocodeHit(
          label: label,
          point: LatLng(lat, lon),
          region: props['region'] as String?,
          country: props['country'] as String?,
        ),
      );
    }
    return out;
  }

  /// Só a polilinha (compatível com código existente).
  Future<List<LatLng>> route({
    required LatLng from,
    required LatLng to,
  }) async {
    final r = await routeWithMetrics(from: from, to: to);
    return r.points;
  }

  Future<OrsRouteResult> routeWithMetrics({
    required LatLng from,
    required LatLng to,
  }) async {
    final key = _apiKey;
    if (key == null) {
      throw StateError('ORS_API_KEY não configurada.');
    }
    final uri = Uri.parse('$_base/v2/directions/driving-car/geojson');
    final res = await _client.post(
      uri,
      headers: {
        'Authorization': key,
        'Content-Type': 'application/json',
        'Accept': 'application/json, application/geo+json',
      },
      body: jsonEncode({
        'coordinates': [
          [from.longitude, from.latitude],
          [to.longitude, to.latitude],
        ],
        'instructions': false,
      }),
    );
    if (res.statusCode >= 400) {
      throw StateError('Directions ${res.statusCode}: ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final features = data['features'] as List? ?? const [];
    if (features.isEmpty) {
      return const OrsRouteResult(
        points: [],
        durationSeconds: 0,
        distanceMeters: 0,
      );
    }
    final first = features.first as Map<String, dynamic>;
    final props = first['properties'] as Map<String, dynamic>? ?? const {};
    final summary = props['summary'] as Map<String, dynamic>? ?? const {};
    final duration = (summary['duration'] as num?)?.round() ?? 0;
    final distance = (summary['distance'] as num?)?.toDouble() ?? 0.0;

    final geom = first['geometry'] as Map<String, dynamic>;
    final coords = geom['coordinates'] as List;
    final points = <LatLng>[
      for (final c in coords)
        LatLng(
          ((c as List)[1] as num).toDouble(),
          (c[0] as num).toDouble(),
        ),
    ];
    return OrsRouteResult(
      points: points,
      durationSeconds: duration,
      distanceMeters: distance,
    );
  }

  void dispose() {
    _client.close();
  }
}

/// Estimativa grosseira quando não há ORS (velocidade urbana ~25 km/h).
Duration etaStraightLineApprox({
  required LatLng from,
  required LatLng to,
  double assumedKmh = 25,
}) {
  const d = Distance();
  final meters = d.as(LengthUnit.Meter, from, to);
  if (meters <= 0) return Duration.zero;
  final hours = (meters / 1000) / assumedKmh;
  return Duration(seconds: (hours * 3600).round().clamp(1, 86400));
}
