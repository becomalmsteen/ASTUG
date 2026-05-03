import 'package:latlong2/latlong.dart';

double? _asFiniteDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) {
    final d = v.toDouble();
    return d.isFinite ? d : null;
  }
  if (v is String) return double.tryParse(v.trim());
  return null;
}

/// Converte uma linha Supabase (`Map`) num `LatLng` apenas se `lat` e `lng`
/// forem números finitos (evita `LatLng(NaN, NaN)`).
LatLng? safeLatLngFromRow(Map<String, dynamic> row) {
  final lat = _asFiniteDouble(row['lat']);
  final lng = _asFiniteDouble(row['lng']);
  if (lat == null || lng == null) return null;
  if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
  return LatLng(lat, lng);
}
