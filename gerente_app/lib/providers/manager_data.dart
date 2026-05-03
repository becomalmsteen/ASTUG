// IMPORTS DOS PROVIDERS DO GERENTE
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Gerenciamento de estado
import 'package:supabase_flutter/supabase_flutter.dart'; // Cliente Supabase

import 'auth_providers.dart'; // Cliente Supabase compartilhado

/// Cidade sintética em `routes.city_id`; o fluxo atual do gerente não pede cidade ao utilizador.
const kRoutesInternalCityPlaceholder = 'Astug';

/// PROVIDER DE LISTA DE ITINERÁRIOS
///
/// Busca todos os itinerários disponíveis no sistema.
/// Usado em:
/// - Dropdown de itinerário ao criar rota
/// - Seletor/filtro de itinerário na lista de rotas
///
/// Política RLS: itinerarios_select_authenticated (todos autenticados)
final itinerariosListProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final c = ref.watch(supabaseClientProvider);
  final rows = await c
      .from('itinerarios')
      .select()
      .order('ordem')
      .order('nome');
  return List<Map<String, dynamic>>.from(rows);
});

/// PROVIDER DE LISTA DE CIDADES
///
/// Busca todas as cidades disponíveis no sistema.
/// Usado em:
/// - Dropdown de cidades ao criar rota
/// - Listagem geral de cidades
///
/// Política RLS necessária: cities_select_manager
final citiesListProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final c = ref.watch(supabaseClientProvider); // Obter cliente Supabase
  final rows = await c
      .from('cities') // Tabela cities
      .select() // Todas as colunas
      .order('name'); // Ordenar por nome
  return List<Map<String, dynamic>>.from(rows); // Converter para lista tipada
});

/// PROVIDER DE LISTA DE ROTAS
///
/// Busca todas as rotas com informações completas.
/// Inclui JOIN com cities para mostrar nome da cidade.
///
/// Campos retornados:
/// - id: ID único da rota
/// - name: Nome da rota (ex: "R1", "Centro-Norte")
/// - capacity: Lotação máxima (geralmente 45)
/// - city_id: ID da cidade (chave estrangeira)
/// - school_lat/lng: Coordenadas da escola (para mapa)
/// - cities(name): Nome da cidade (via JOIN)
///
/// Política RLS necessária: routes_select_manager
final routesListProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final c = ref.watch(supabaseClientProvider); // Obter cliente Supabase
  final rows = await c.from('routes').select(
        'id, name, capacity, city_id, school_lat, school_lng, '
        'itinerario_id, departure_display, vehicle_kind, '
        'itinerarios(nome), cities(name), route_paradas(id, nome, sort_order)',
      )
      .order('name');
  return List<Map<String, dynamic>>.from(rows); // Converter para lista tipada
});

/// PROVIDER DE LISTA DE PESSOAS (USUÁRIOS)
///
/// Busca todos os usuários do sistema via Edge Function.
/// Usado para:
/// - Dropdown de motoristas ao criar/editar rota
/// - Listagem geral de usuários
///
/// IMPORTANTE: Usa Edge Function 'admin-list-profiles' em vez de query direta
/// porque requer acesso administrativo a todos os perfis, independente de RLS.
///
/// Retorna lista com campos: id, email, full_name, role, phone, etc.
final peopleListProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final c = ref.watch(supabaseClientProvider); // Obter cliente Supabase

  // Chamar Edge Function administrativa
  final res = await c.functions.invoke('admin-list-profiles');

  // Verificar resposta da função
  if (res.status != 200) {
    throw Exception(res.data ?? 'status=${res.status}');
  }

  final data = res.data;

  // Processar diferentes formatos de resposta
  if (data is Map && data['rows'] is List) {
    return List<Map<String, dynamic>>.from(data['rows'] as List);
  }

  if (data is String) {
    // Fallback caso o runtime devolva JSON como string
    throw Exception('Resposta inesperada: $data');
  }

  throw Exception('Resposta inesperada do servidor.');
});

/// FUNÇÃO AUXILIAR: OBTER/CRIR CIDADE POR NOME
///
/// Lógica "upsert": busca cidade existente, se não encontrar cria nova.
///
/// Fluxo:
/// 1. Valida nome (não vazio)
/// 2. Busca cidade existente (case-insensitive)
/// 3. Se encontrar, retorna ID existente
/// 4. Se não encontrar, cria nova cidade e retorna ID
///
/// Por que usar esta função?
/// - Evita duplicação de cidades
/// - Permite digitação livre no campo cidade
/// - Simplifica UI do gerente
///
/// Políticas RLS necessárias:
/// - cities_select_manager (para busca)
/// - cities_insert_manager (para criação)
///
/// @param client Cliente Supabase autenticado
/// @param rawName Nome da cidade (pode ter espaços/case diferente)
/// @returns ID da cidade (existente ou recém-criada)
Future<String> ensureCityByName(SupabaseClient client, String rawName) async {
  // 1. Limpar e validar nome
  final name = rawName.trim();
  if (name.isEmpty) {
    throw ArgumentError('Nome da cidade vazio.');
  }

  // 2. Buscar cidade existente (case-insensitive)
  final existing = await client
      .from('cities')
      .select('id, name')
      .ilike('name', name) // case-insensitive
      .limit(1)
      .maybeSingle(); // pode não encontrar

  // 3. Se existir, retornar ID
  if (existing != null) {
    return existing['id'] as String;
  }

  // 4. Se não existir, criar nova cidade
  final inserted = await client
      .from('cities')
      .insert({'name': name})
      .select('id')
      .single();
  return inserted['id'] as String;
}
