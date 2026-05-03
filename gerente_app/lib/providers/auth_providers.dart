// IMPORTS DE AUTENTICAÇÃO E SUPABASE
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Gerenciamento de estado
import 'package:supabase_flutter/supabase_flutter.dart'; // Cliente Supabase e autenticação

import '../core/supabase.dart'; // Configuração do cliente Supabase

/// PROVIDER DO CLIENTE SUPABASE
///
/// Fornece acesso global ao cliente Supabase configurado.
///
/// Uso:
/// ```dart
/// final client = ref.read(supabaseClientProvider);
/// final data = await client.from('tabela').select();
/// ```
///
/// Este provider é a base para todas as operações com o banco de dados.
final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) =>
      supabaseClient, // Retorna o cliente configurado em ../core/supabase.dart
);

/// PROVIDER DE ESTADO DE AUTENTICAÇÃO
///
/// Monitora mudanças no estado de autenticação do usuário.
///
/// Estados possíveis:
/// - AuthState(initialSession: null): Usuário não logado
/// - AuthState(initialSession: Session): Usuário logado
/// - AuthState(initialSession: Session, changed: true): Sessão alterada
///
/// Uso típico:
/// ```dart
/// final authState = ref.watch(authSessionProvider);
/// final isLoggedIn = authState.value?.session != null;
/// ```
///
/// Importante para:
/// - Redirecionar para login quando não autenticado
/// - Atualizar UI quando usuário faz login/logout
/// - Obter token JWT para requisições
final authSessionProvider = StreamProvider<AuthState>((ref) {
  // Escuta mudanças de autenticação do Supabase
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

/// PROVIDER DO PERFIL DO USUÁRIO LOGADO
///
/// Busca dados completos do perfil do usuário autenticado.
///
/// Campos retornados da tabela profiles:
/// - id: UUID do usuário (igual ao auth.users.id)
/// - email: Email do usuário
/// - full_name: Nome completo
/// - role: Papel ('manager', 'driver', 'student', 'both')
/// - phone: Telefone (opcional)
/// - created_at: Data de criação
/// - updated_at: Data de atualização
///
/// Fluxo:
/// 1. Obtém cliente Supabase
/// 2. Pega ID do usuário autenticado
/// 3. Busca perfil na tabela profiles
/// 4. Retorna null se não encontrado ou usuário não logado
///
/// Política RLS necessária: profiles_select_self (usuário vê próprio perfil)
///
/// Uso:
/// ```dart
/// final profile = ref.watch(profileRowProvider);
/// final userRole = profile.value?['role'];
/// final userName = profile.value?['full_name'];
/// ```
final profileRowProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  // 1. Obter cliente Supabase
  final client = ref.watch(supabaseClientProvider);

  // 2. Obter ID do usuário autenticado
  final uid = client.auth.currentUser?.id;
  if (uid == null) return null; // Usuário não logado

  // 3. Buscar perfil do usuário
  final row = await client
      .from('profiles')
      .select() // Todas as colunas
      .eq('id', uid) // Filtrar por ID do usuário
      .maybeSingle(); // Pode retornar null

  return row;
});
