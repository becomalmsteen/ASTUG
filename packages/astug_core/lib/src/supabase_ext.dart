import 'package:supabase_flutter/supabase_flutter.dart';

extension AstugSupabase on SupabaseClient {
  /// Stream da tabela [bus_positions] para [routeId] (Realtime).
  Stream<List<Map<String, dynamic>>> busPositionsStream(String routeId) {
    return from('bus_positions')
        .stream(primaryKey: ['route_id', 'bus_index'])
        .eq('route_id', routeId);
  }
}
