import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/gerente_error_format.dart';
import '../providers/auth_providers.dart';
import '../providers/manager_data.dart';
import '../widgets/astug_header.dart';

const _roles = <String>['student', 'driver', 'both', 'manager'];

const _kCityNone = '__none__';
const _kRouteNone = '__none__';

/// Filtro explícito: rotas sem `itinerario_id` na base (legado).
const _kLegacyItineraryFilter = '__astug_legacy_route_no_itinerario__';

/// Extrai `user_id` do JSON devolvido pela Edge Function `admin-create-user`.
String? _userIdFromFunctionResponse(dynamic data) {
  Map<String, dynamic>? map;
  if (data is Map) {
    map = Map<String, dynamic>.from(data);
  } else if (data is String) {
    try {
      final decoded = jsonDecode(data);
      if (decoded is Map) {
        map = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
  }
  if (map == null) return null;
  final v = map['user_id'];
  if (v is String && v.isNotEmpty) return v;
  return null;
}

List<Map<String, dynamic>> _profilesAlunosTab(
  List<Map<String, dynamic>> rows,
) {
  return rows
      .where((p) {
        final r = p['role'] as String? ?? 'student';
        return r == 'student' || r == 'both';
      })
      .toList();
}

List<Map<String, dynamic>> _profilesMotoristasTab(
  List<Map<String, dynamic>> rows,
) {
  return rows
      .where((p) {
        final r = p['role'] as String? ?? 'student';
        return r == 'driver' || r == 'both';
      })
      .toList();
}

List<Map<String, dynamic>> _profilesGestoresTab(
  List<Map<String, dynamic>> rows,
) {
  return rows
      .where((p) => (p['role'] as String?) == 'manager')
      .toList();
}

class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen>
    with TickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  /// Mapeia o índice da aba ativa para o papel inicial do FAB:
  /// 0=Alunos -> student, 1=Motoristas -> driver, 2=Gestores -> manager.
  String _roleForTabIndex(int index) {
    switch (index) {
      case 1:
        return 'driver';
      case 2:
        return 'manager';
      case 0:
      default:
        return 'student';
    }
  }

  AstugHeader _header(BuildContext context) => AstugHeader(
        subtitle: 'Pessoas',
        onAvatarTap: () => showAstugAvatarPlaceholder(context),
      );

  Future<void> _openEditor(
    BuildContext context, {
    Map<String, dynamic>? person,
    String? initialRole,
  }) async {
    List<Map<String, dynamic>> cities = const [];
    List<Map<String, dynamic>> routes = const [];
    List<Map<String, dynamic>> itinerarios = const [];
    try {
      cities = await ref.read(citiesListProvider.future);
    } catch (_) {}
    try {
      routes = await ref.read(routesListProvider.future);
    } catch (_) {}
    try {
      itinerarios = await ref.read(itinerariosListProvider.future);
    } catch (_) {}
    if (!context.mounted) return;

    final client = ref.read(supabaseClientProvider);

    String? currentRouteId;
    int? currentBusIndex;
    if (person != null) {
      try {
        final rs = await client
            .from('route_students')
            .select('route_id')
            .eq('user_id', person['id'])
            .maybeSingle();
        currentRouteId = rs?['route_id'] as String?;
      } catch (_) {}
      try {
        final rd = await client
            .from('route_drivers')
            .select('route_id, bus_index')
            .eq('user_id', person['id'])
            .maybeSingle();
        currentRouteId ??= rd?['route_id'] as String?;
        currentBusIndex = rd?['bus_index'] as int?;
      } catch (_) {}
    }
    if (!context.mounted) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => _PersonEditor(
          person: person,
          cities: cities,
          routes: routes,
          itinerarios: itinerarios,
          initialRouteId: currentRouteId,
          initialBusIndex: currentBusIndex,
          lockedRole: person == null ? initialRole : null,
        ),
      ),
    );
    ref.invalidate(peopleListProvider);
    ref.invalidate(citiesListProvider);
  }

  Widget _peopleListForTab(
    BuildContext context, {
    required List<Map<String, dynamic>> rows,
    required String emptyMessage,
  }) {
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(emptyMessage, textAlign: TextAlign.center),
        ),
      );
    }
    return Scrollbar(
      thumbVisibility: true,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: rows.length,
        itemBuilder: (context, i) {
          final p = rows[i];
          final email = p['email'] as String? ?? '';
          final role = p['role'] as String? ?? 'student';
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(
                  role == 'driver'
                      ? Icons.directions_bus
                      : role == 'manager'
                          ? Icons.admin_panel_settings
                          : Icons.school,
                ),
              ),
              title: Text(p['full_name'] as String? ?? email),
              subtitle: Text(
                '$email · $role'
                '${p['school_name'] != null ? ' · ${p['school_name']}' : ''}',
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _openEditor(context, person: p),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(peopleListProvider);
    final showNonManagerHint = ref.watch(profileRowProvider).maybeWhen(
          data: (p) => p != null && (p['role'] as String?) != 'manager',
          orElse: () => false,
        );
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Column(
        children: [
          _header(context),
          if (showNonManagerHint)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Material(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'A sua conta não tem papel "manager" no perfil. Com RLS, só '
                    'vê o seu próprio utilizador na lista — mesmo que existam mais '
                    'linhas na base de dados. Promova a conta em '
                    'public.profiles (role = manager) e volte a abrir esta página. '
                    'Ver supabase/diagnostics/gerente_sync_profiles.sql.',
                    style: TextStyle(
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            ),
          Material(
            color: scheme.surfaceContainerHighest,
            child: TabBar(
              controller: _tab,
              labelColor: scheme.primary,
              unselectedLabelColor: scheme.onSurfaceVariant,
              indicatorColor: scheme.primary,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(
                  child: async.maybeWhen(
                    data: (rows) => Text(
                      'Alunos (${_profilesAlunosTab(rows).length})',
                    ),
                    orElse: () => const Text('Alunos'),
                  ),
                ),
                Tab(
                  child: async.maybeWhen(
                    data: (rows) => Text(
                      'Motoristas (${_profilesMotoristasTab(rows).length})',
                    ),
                    orElse: () => const Text('Motoristas'),
                  ),
                ),
                Tab(
                  child: async.maybeWhen(
                    data: (rows) => Text(
                      'Gestores (${_profilesGestoresTab(rows).length})',
                    ),
                    orElse: () => const Text('Gestores'),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Erro: $e'),
                ),
              ),
              data: (rows) {
                if (rows.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Sem utilizadores registados.'),
                    ),
                  );
                }
                final alunos = _profilesAlunosTab(rows);
                final motoristas = _profilesMotoristasTab(rows);
                final gestores = _profilesGestoresTab(rows);
                return TabBarView(
                  controller: _tab,
                  children: [
                    _peopleListForTab(
                      context,
                      rows: alunos,
                      emptyMessage:
                          'Nenhum aluno (papel student ou both) nesta lista.',
                    ),
                    _peopleListForTab(
                      context,
                      rows: motoristas,
                      emptyMessage:
                          'Nenhum motorista (papel driver ou both) nesta lista.',
                    ),
                    _peopleListForTab(
                      context,
                      rows: gestores,
                      emptyMessage:
                          'Nenhuma conta gestor (papel manager).',
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(
          context,
          initialRole: _roleForTabIndex(_tab.index),
        ),
        icon: const Icon(Icons.person_add),
        label: const Text('Nova pessoa'),
      ),
    );
  }
}

class _PersonEditor extends ConsumerStatefulWidget {
  const _PersonEditor({
    this.person,
    required this.cities,
    required this.routes,
    this.itinerarios = const [],
    this.initialRouteId,
    this.initialBusIndex,
    this.lockedRole,
  });

  final Map<String, dynamic>? person;
  final List<Map<String, dynamic>> cities;
  final List<Map<String, dynamic>> routes;
  final List<Map<String, dynamic>> itinerarios;
  final String? initialRouteId;
  final int? initialBusIndex;

  /// Quando definido, o dropdown de papel inicia com este valor e fica
  /// desabilitado (caso de criação a partir do FAB de uma aba específica).
  final String? lockedRole;

  @override
  ConsumerState<_PersonEditor> createState() => _PersonEditorState();
}

class _PersonEditorState extends ConsumerState<_PersonEditor> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late final TextEditingController _phone;
  late final TextEditingController _school;
  late final TextEditingController _address;
  late String _role;
  String? _cityId;
  String? _routeId;
  /// Para **aluno / ambos**: itinerário obrigatório quando existem registos na tabela.
  /// Para **motorista só**: opcional (`null` = mostrar todas as linhas ao escolher rota).
  String? _itinerarioFilterId;
  int _busIndex = 1;
  bool _saving = false;

  bool get _isNew => widget.person == null;

  @override
  void initState() {
    super.initState();
    final p = widget.person;
    _name = TextEditingController(text: p?['full_name'] as String? ?? '');
    _email = TextEditingController(text: p?['email'] as String? ?? '');
    _password = TextEditingController();
    _phone = TextEditingController(text: p?['phone'] as String? ?? '');
    _school =
        TextEditingController(text: p?['school_name'] as String? ?? '');
    _address =
        TextEditingController(text: p?['address_text'] as String? ?? '');
    _role = p?['role'] as String? ?? widget.lockedRole ?? 'student';
    _cityId = p?['city_id'] as String?;
    _routeId = widget.initialRouteId;
    _busIndex = widget.initialBusIndex ?? 1;
    final ir = widget.initialRouteId;
    if (ir != null) {
      for (final r in widget.routes) {
        if (r['id'] == ir) {
          final iid = r['itinerario_id'];
          if (iid != null && iid.toString().isNotEmpty) {
            _itinerarioFilterId = iid.toString();
          } else if (_hasRoutesWithoutItinerario()) {
            _itinerarioFilterId = _kLegacyItineraryFilter;
          }
          break;
        }
      }
    }
  }

  bool _hasRoutesWithoutItinerario() {
    return widget.routes.any((r) => r['itinerario_id'] == null);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _school.dispose();
    _address.dispose();
    super.dispose();
  }

  bool get _isStudentLike => _role == 'student' || _role == 'both';
  bool get _isDriverLike => _role == 'driver' || _role == 'both';
  bool get _showRoutePicker => _isStudentLike || _isDriverLike;

  List<Map<String, dynamic>> _routesMatchingItinerario(String? itinId) {
    if (itinId == _kLegacyItineraryFilter) {
      return widget.routes
          .where((r) => r['itinerario_id'] == null)
          .toList();
    }
    if (itinId != null && itinId.isNotEmpty) {
      return widget.routes.where((r) => r['itinerario_id'] == itinId).toList();
    }
    return widget.routes;
  }

  List<Map<String, dynamic>> get _routesForPicker {
    if (_isStudentLike && widget.itinerarios.isNotEmpty) {
      if (_itinerarioFilterId == null) return [];
      return _routesMatchingItinerario(_itinerarioFilterId);
    }
    return _routesMatchingItinerario(_itinerarioFilterId);
  }


  /// Lista para o dropdown: inclui rota atual se estiver fora do filtro (edição legada).

  List<Map<String, dynamic>> get _routesForDropdown {
    final pick = _routesForPicker;
    final id = _routeId;
    if (id == null) return pick;
    if (pick.any((r) => r['id'] == id)) return pick;
    final extra = widget.routes.where((r) => r['id'] == id).toList();
    if (extra.isNotEmpty) return [...extra, ...pick];
    return [
      <String, dynamic>{
        'id': id,
        'name': 'Rota não listada',
        'itinerarios': null,
        'cities': null,
      },
      ...pick,
    ];
  }

  static String _routeDropdownLabel(Map<String, dynamic> r) {
    final name = r['name'] as String? ?? '';
    dynamic it = r['itinerarios'];
    final iNome = it is Map ? it['nome'] as String? : null;
    dynamic ct = r['cities'];
    final cNome = ct is Map ? ct['name'] as String? : null;
    final bits = <String>[];
    if (iNome != null && iNome.isNotEmpty) bits.add(iNome);
    if (cNome != null && cNome.isNotEmpty) bits.add(cNome);
    return bits.isEmpty ? name : '$name · ${bits.join(' · ')}';
  }

  Future<void> _save() async {
    if (_saving) return;
    final client = ref.read(supabaseClientProvider);
    final name = _name.text.trim();
    final email = _email.text.trim();
    final emailNorm = email.toLowerCase();

    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('E-mail é obrigatório.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      String? targetId = widget.person?['id'] as String?;
      var waitForProfileRow = false;

      if (targetId == null) {
        // Tenta encontrar um perfil já criado (o utilizador deve ter sido
        // criado no Supabase Auth; aqui só editamos o perfil).
        final existing = await client
            .from('profiles')
            .select('id')
            .eq('email', emailNorm)
            .maybeSingle();
        if (existing == null) {
          // Tentativa opcional: criar o Auth user via Edge Function (server-side).
          // Isso evita expor a service_role no app.
          final pwd = _password.text;
          if (pwd.trim().isEmpty) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Este e-mail ainda não existe no Auth. Informe uma senha '
                    'para o app criar o utilizador automaticamente.',
                  ),
                ),
              );
            }
            return;
          }

          String? newUserId;
          try {
            final res = await client.functions.invoke(
              'admin-create-user',
              body: {
                'email': emailNorm,
                'password': pwd,
                'full_name': name.isEmpty ? null : name,
                'role': _role,
              },
            );
            if (res.status != 200) {
              throw Exception(res.data ?? 'status=${res.status}');
            }
            newUserId = _userIdFromFunctionResponse(res.data);
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Não foi possível criar o utilizador no Auth automaticamente.\n'
                    'Erro: $e\n'
                    'Alternativa: crie no Supabase Studio → Authentication → Users.',
                  ),
                ),
              );
            }
            return;
          }

          waitForProfileRow = true;
          // O user_id da função é fiável; não exigimos SELECT (RLS ou formato
          // da resposta podiam esconder a linha mesmo com o trigger OK).
          if (newUserId != null && newUserId.isNotEmpty) {
            targetId = newUserId;
          } else {
            // Função antiga sem user_id no JSON: tenta ler o perfil (manager vê todas as linhas).
            String? createdId;
            const attempts = 8;
            const retryDelay = Duration(milliseconds: 400);
            for (var i = 0; i < attempts; i++) {
              final byEmail = await client
                  .from('profiles')
                  .select('id')
                  .eq('email', emailNorm)
                  .maybeSingle();
              if (byEmail != null) {
                createdId = byEmail['id'] as String;
                break;
              }
              await Future<void>.delayed(retryDelay);
            }
            if (createdId == null) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Utilizador criado no Auth, mas não foi possível obter o id '
                      'do perfil. Atualize a Edge Function admin-create-user para '
                      'devolver user_id no JSON, e confirme que o trigger '
                      'handle_new_user está aplicado na base.',
                    ),
                  ),
                );
              }
              return;
            }
            targetId = createdId;
          }
        } else {
          targetId = existing['id'] as String;
        }
      }

      final tid = targetId;

      final update = <String, dynamic>{
        'full_name': name.isEmpty ? null : name,
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'school_name':
            _school.text.trim().isEmpty ? null : _school.text.trim(),
        'address_text':
            _address.text.trim().isEmpty ? null : _address.text.trim(),
        'role': _role,
        'city_id': _cityId,
      };
      if (waitForProfileRow) {
        const attempts = 12;
        const retryDelay = Duration(milliseconds: 350);
        var profileReady = false;
        for (var i = 0; i < attempts; i++) {
          await client.from('profiles').update(update).eq('id', tid);
          // Não fiar em .update().select(): o RETURNING pode vir vazio com RLS.
          final visible = await client
              .from('profiles')
              .select('id')
              .eq('id', tid)
              .maybeSingle();
          if (visible != null) {
            profileReady = true;
            break;
          }
          await Future<void>.delayed(retryDelay);
        }
        if (!profileReady) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Não foi possível confirmar o perfil após criar o Auth. '
                  'Copie o index.ts atual (com upsert em profiles) para a Edge '
                  'Function, reinicie o container, e confirme role=manager na '
                  'sua conta. id=$tid',
                ),
              ),
            );
          }
          return;
        }
      } else {
        await client.from('profiles').update(update).eq('id', tid);
      }

      // Vínculo à rota (alunos).
      if (_isStudentLike) {
        if (widget.itinerarios.isNotEmpty && _itinerarioFilterId == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Escolha primeiro um itinerário (obrigatório). '
                  '“Mostrar todas” não existe para alunos: cada linha fica sempre '
                  'registada sob um itinerário na base.',
                ),
              ),
            );
          }
          return;
        }
        if (_routeId == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Selecione uma rota para o aluno.'),
              ),
            );
          }
          return;
        }
        final rid = _routeId!;
        // Remove vínculos anteriores dessa pessoa.
        final res = await client.functions.invoke(
          'admin-assign-student-route',
          body: {
            'user_id': tid,
            'route_id': rid,
          },
        );
        if (res.status != 200) {
          throw Exception(res.data ?? 'status=${res.status}');
        }
      } else {
        await client
            .from('route_students')
            .delete()
            .eq('user_id', tid);
      }

      // Vínculo à rota (motoristas) + ônibus — opcional: pode atribuir só em Rotas.
      if (_isDriverLike) {
        final rid = _routeId;
        if (rid != null) {
          final res = await client.functions.invoke(
            'admin-assign-driver-route',
            body: {
              'route_id': rid,
              'user_id': tid,
              'bus_index': _busIndex,
            },
          );
          if (res.status != 200) {
            final data = res.data;
            final msg = data is Map && data['error'] != null
                ? data['error']
                : 'status=${res.status}';
            throw Exception(msg);
          }
        } else {
          await client.from('route_drivers').delete().eq('user_id', tid);
        }
      } else {
        await client.from('route_drivers').delete().eq('user_id', tid);
      }

      if (mounted) {
        ref.invalidate(peopleListProvider);
        ref.invalidate(profileRowProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Guardado.')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${formatGerenteError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          AstugHeader(
            subtitle: _isNew ? 'Nova pessoa' : 'Editar pessoa',
            onAvatarTap: () => showAstugAvatarPlaceholder(context),
            actions: [
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_isNew)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Dica: se o utilizador ainda não existir no Auth, '
                      'informe uma senha e o app tentará criar automaticamente '
                      '(Edge Function).',
                    ),
                  ),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Nome completo',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _email,
                  enabled: _isNew,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail (login)',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_isNew) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Senha (para criar no Auth)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Telefone',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _role,
                  decoration: InputDecoration(
                    labelText: 'Papel',
                    border: const OutlineInputBorder(),
                    suffixIcon: widget.lockedRole != null
                        ? const Icon(Icons.lock_outline, size: 18)
                        : null,
                    helperText: widget.lockedRole != null
                        ? 'Definido pela aba ativa em Pessoas.'
                        : null,
                  ),
                  items: _roles
                      .map(
                        (r) => DropdownMenuItem(value: r, child: Text(r)),
                      )
                      .toList(),
                  onChanged: widget.lockedRole != null
                      ? null
                      : (v) {
                          if (v == null) return;
                          final prev = _role;
                          setState(() {
                            _role = v;
                            if (!_showRoutePicker) {
                              _routeId = null;
                            } else if (v == 'driver') {
                              _itinerarioFilterId = null;
                            } else if (prev == 'driver' &&
                                (v == 'student' || v == 'both')) {
                              _itinerarioFilterId = null;
                              _routeId = null;
                            }
                          });
                        },
                ),
                const SizedBox(height: 8),
                if (_role == 'student' || _role == 'both') ...[
                  TextField(
                    controller: _school,
                    decoration: const InputDecoration(
                      labelText: 'Escola',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                DropdownButtonFormField<String>(
                  value: _cityId ?? _kCityNone,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cidade onde mora',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: _kCityNone,
                      child: Text('— não definida —'),
                    ),
                    for (final c in widget.cities)
                      DropdownMenuItem(
                        value: c['id'] as String,
                        child: Text(c['name'] as String? ?? ''),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _cityId = (v == null || v == _kCityNone) ? null : v;
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _address,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Endereço',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_showRoutePicker) ...[
                  const SizedBox(height: 8),
                  if (_isStudentLike)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Primeiro escolha o itinerário da linha, depois a linha '
                        '(obrigatório para alunos). Isto não tem a ver com “cidade '
                        'onde mora”.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  if (_role == 'driver')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Pode usar “Filtrar rotas” abaixo se houver muitas linhas, '
                        'ou deixar em “Todas” e escolher a rota livremente.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  if (_isStudentLike && widget.itinerarios.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      value: _itinerarioFilterId,
                      hint: const Text(
                        'Escolha um itinerário por favor (obrigatório)',
                      ),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Itinerário *',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final it in widget.itinerarios)
                          DropdownMenuItem<String>(
                            value: it['id'] as String,
                            child: Text(it['nome'] as String? ?? ''),
                          ),
                        if (_hasRoutesWithoutItinerario())
                          const DropdownMenuItem<String>(
                            value: _kLegacyItineraryFilter,
                            child: Text('Linhas antigas sem itinerário'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v == null || !mounted) return;
                        setState(() => _itinerarioFilterId = v);
                      },
                    ),
                    if (_itinerarioFilterId == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Tem de escolher um itinerário para ver e gravar '
                          'a linha deste aluno.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                  ],
                  if (_role == 'driver' && widget.itinerarios.isNotEmpty) ...[
                    DropdownButtonFormField<String?>(
                      value: _itinerarioFilterId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Filtrar rotas (opcional)',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Todas as linhas'),
                        ),
                        for (final it in widget.itinerarios)
                          DropdownMenuItem<String?>(
                            value: it['id'] as String,
                            child: Text(it['nome'] as String? ?? ''),
                          ),
                      ],
                      onChanged: (v) => setState(() => _itinerarioFilterId = v),
                    ),
                    const SizedBox(height: 8),
                  ],
                  DropdownButtonFormField<String>(
                    value: _routeId ?? _kRouteNone,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: _role == 'driver'
                          ? 'Rota (opcional)'
                          : 'Rota do transporte',
                      helperText:
                          _routesForPicker.isEmpty && widget.routes.isNotEmpty
                              ? 'Neste itinerário não há linhas.'
                              : null,
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: _kRouteNone,
                        child: Text('— sem rota —'),
                      ),
                      for (final r in _routesForDropdown)
                        DropdownMenuItem(
                          value: r['id'] as String,
                          child: Text(_routeDropdownLabel(r)),
                        ),
                    ],
                    onChanged: (v) => setState(
                      () => _routeId =
                          (v == null || v == _kRouteNone) ? null : v,
                    ),
                  ),
                  if (_isDriverLike && _role != 'student') ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      value: _busIndex,
                      decoration: const InputDecoration(
                        labelText: 'Ônibus (1 = principal, 2 = suporte)',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('1')),
                        DropdownMenuItem(value: 2, child: Text('2')),
                      ],
                      onChanged: (v) => setState(() => _busIndex = v ?? 1),
                    ),
                  ],
                  if (_showRoutePicker && widget.routes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Nenhuma rota cadastrada no sistema.',
                        style: TextStyle(color: Colors.orange),
                      ),
                    )
                  else if (_showRoutePicker &&
                      widget.routes.isNotEmpty &&
                      _routesForPicker.isEmpty &&
                      _isStudentLike &&
                      _itinerarioFilterId != null &&
                      widget.itinerarios.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Nenhuma linha neste itinerário.',
                        style: TextStyle(color: Colors.orange),
                      ),
                    ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: const Text('Guardar'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
