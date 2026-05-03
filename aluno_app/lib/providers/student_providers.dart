import 'package:astug_core/astug_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase.dart';

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => supabaseClient,
);

final myStudentRouteIdProvider = FutureProvider<String?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final uid = client.auth.currentUser?.id;
  if (uid == null) return null;
  final row = await client
      .from('route_students')
      .select('route_id')
      .eq('user_id', uid)
      .order('route_id')
      .limit(1)
      .maybeSingle();
  return row?['route_id'] as String?;
});

/// Paragem do aluno (perfil) para ETA.
final myStudentStopProvider = FutureProvider<LatLng?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final uid = client.auth.currentUser?.id;
  if (uid == null) return null;
  final row = await client
      .from('profiles')
      .select('address_lat, address_lng')
      .eq('id', uid)
      .maybeSingle();
  final lat = row?['address_lat'] as num?;
  final lng = row?['address_lng'] as num?;
  if (lat == null || lng == null) return null;
  return LatLng(lat.toDouble(), lng.toDouble());
});

/// Ponto da escola na rota (coordenadas definidas pelo gerente).
final myStudentRouteSchoolProvider = FutureProvider<LatLng?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final routeId = await ref.watch(myStudentRouteIdProvider.future);
  if (routeId == null) return null;
  final row = await client
      .from('routes')
      .select('school_lat, school_lng')
      .eq('id', routeId)
      .maybeSingle();
  final lat = row?['school_lat'] as num?;
  final lng = row?['school_lng'] as num?;
  if (lat == null || lng == null) return null;
  return LatLng(lat.toDouble(), lng.toDouble());
});
