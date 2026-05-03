import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase.dart';

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => supabaseClient,
);

final authSessionProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

final profileRowProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final uid = client.auth.currentUser?.id;
  if (uid == null) return null;
  final row = await client.from('profiles').select().eq('id', uid).maybeSingle();
  return row;
});

/// `route_id` da primeira linha em `route_drivers` para o utilizador atual.
/// Devolve `null` sem erro quando não há vínculo — o mapa mostra "sem rota"
/// (o gerente tem de atribuir em `route_drivers` via app ou RPC).
final myRouteIdProvider = FutureProvider<String?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final uid = client.auth.currentUser?.id;
  if (uid == null) return null;
  // Não force bus_index=1: se o gerente atribuir ônibus 2 (suporte),
  // o motorista ainda precisa carregar a rota.
  final row = await client
      .from('route_drivers')
      .select('route_id, bus_index')
      .eq('user_id', uid)
      .order('bus_index', ascending: true)
      .limit(1)
      .maybeSingle();
  return row?['route_id'] as String?;
});
