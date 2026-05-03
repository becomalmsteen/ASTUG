// IMPORTS DA TELA DE DETALHES DA ROTA
import 'package:flutter/material.dart'; // UI básica do Flutter
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Gerenciamento de estado
import 'package:go_router/go_router.dart'; // Navegação

// Imports locais do projeto
import '../core/gerente_error_format.dart'; // Formatação de erros
import '../core/person_option_label.dart'; // Labels para pessoas
import '../providers/auth_providers.dart'; // Autenticação e cliente Supabase
import '../providers/manager_data.dart'; // Providers de dados do gerente
import '../widgets/astug_header.dart'; // Header padrão ASTUG

/// TELA DE DETALHES DA ROTA
///
/// Esta tela mostra informações completas de uma rota específica e permite:
/// 1. Visualizar dados da rota (nome, capacidade, cidade)
/// 2. Gerenciar motoristas atribuídos (ônibus 1 e 2)
/// 3. Gerenciar alunos atribuídos à rota
/// 4. Ver/editar coordenadas da escola
/// 5. Apagar a rota inteira
///
/// Parâmetro obrigatório:
/// - routeId: ID da rota a ser detalhada (via URL)
///
/// Tabelas envolvidas:
/// - routes: dados principais da rota
/// - cities: nome da cidade (via JOIN)
/// - route_drivers: motoristas atribuídos
/// - route_students: alunos atribuídos
class RouteDetailScreen extends ConsumerStatefulWidget {
  const RouteDetailScreen({super.key, required this.routeId});

  /// ID da rota a ser detalhada (vem da URL)
  final String routeId;

  @override
  ConsumerState<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends ConsumerState<RouteDetailScreen> {
  // VARIÁVEIS DE ESTADO
  int _reloadKey = 0; // Chave para forçar rebuild do FutureBuilder
  bool _assigningDriver =
      false; // Indica se está em processo de atribuir motorista

  /// FORÇAR RECARREGAMENTO DOS DADOS
  ///
  /// Usa duas estratégias:
  /// 1. ref.invalidate(): invalida o provider para buscar dados novos
  /// 2. setState(_reloadKey++): força rebuild do FutureBuilder com nova chave
  ///
  /// Chamado após operações que alteram dados (atribuir motorista, etc.)
  Future<void> _reload() async {
    ref.invalidate(routesListProvider);
    setState(() => _reloadKey++);
  }

  @override
  Widget build(BuildContext context) {
    final client = ref.watch(supabaseClientProvider); // Obter cliente Supabase

    // BUSCAR DADOS DA ROTA ESPECÍFICA
    //
    // FutureBuilder em vez de FutureProvider porque:
    // - Dados são específicos desta tela (não compartilhados)
    // - Precisamos controle fino sobre recarregamento
    // - Key _reloadKey força nova busca quando necessário
    return FutureBuilder<Map<String, dynamic>?>(
      key: ValueKey<int>(_reloadKey), // Chave para forçar rebuild
      future: client
          .from('routes')
          .select(
            'id, name, capacity, city_id, school_lat, school_lng, '
            'itinerario_id, itinerarios(nome), cities(name)',
          )
          .eq('id', widget.routeId)
          .maybeSingle(),
      builder: (context, snap) {
        // ESTADO DE ERRO - Falha ao buscar dados da rota
        if (snap.hasError) {
          return Scaffold(
            body: Column(
              children: [
                AstugHeader(
                  subtitle: 'Detalhes da rota',
                  onAvatarTap: () => showAstugAvatarPlaceholder(context),
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 48),
                          const SizedBox(height: 16),
                          Text(
                            formatGerenteError(
                              snap.error!,
                            ), // Formatação amigável do erro
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => ref.invalidate(routesListProvider),
                            child: const Text('Tentar outra vez'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        // ESTADO DE CARREGAMENTO - Buscando dados da rota
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return Scaffold(
            body: Column(
              children: [
                AstugHeader(
                  subtitle: 'Detalhes da rota',
                  onAvatarTap: () => showAstugAvatarPlaceholder(context),
                ),
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          );
        }
        // ESTADO DE DADOS CARREGADOS - Processar informações da rota
        final route = snap.data;

        // ESTADO DE ROTA NÃO ENCONTRADA - Pode ter sido deletada
        if (route == null) {
          return Scaffold(
            body: Column(
              children: [
                AstugHeader(
                  subtitle: 'Rota',
                  onAvatarTap: () => showAstugAvatarPlaceholder(context),
                ),
                const Expanded(
                  child: Center(child: Text('Rota não encontrada.')),
                ),
              ],
            ),
          );
        }
        final city = route['cities'];
        final cityName = city is Map ? city['name'] as String? : null;
        final itinerario = route['itinerarios'];
        final itinerarioNome =
            itinerario is Map ? itinerario['nome'] as String? : null;
        return Scaffold(
          body: Column(
            children: [
              AstugHeader(
                subtitle: itinerarioNome != null
                    ? '${route['name'] ?? 'Rota'} · $itinerarioNome'
                    : '${route['name'] ?? 'Rota'} · ${cityName ?? '—'}',
                onAvatarTap: () => showAstugAvatarPlaceholder(context),
                actions: [
                  IconButton(
                    tooltip: 'Voltar',
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/rotas');
                      }
                    },
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                ],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      '${cityName ?? '—'} · ${route['capacity'] ?? '?'} lugares',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    _RouteSchoolSection(
                      routeId: widget.routeId,
                      initialLat: route['school_lat'] as num?,
                      initialLng: route['school_lng'] as num?,
                      onSaved: _reload,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _sendNotificationDialog(
                            context,
                            onlyStudents: true,
                          ),
                          icon: const Icon(Icons.school),
                          label: const Text('Aviso aos alunos'),
                        ),
                        FilledButton.icon(
                          onPressed: () => _sendNotificationDialog(
                            context,
                            onlyDrivers: true,
                          ),
                          icon: const Icon(Icons.directions_bus),
                          label: const Text('Aviso aos motoristas'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _sendNotificationDialog(context),
                          icon: const Icon(Icons.groups),
                          label: const Text('Aviso para todos da rota'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Lotação',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    _RouteLotacaoBlock(
                      key: ValueKey<int>(_reloadKey),
                      routeId: widget.routeId,
                      capacity: (route['capacity'] as int?) ?? 45,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Motoristas',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<dynamic>>(
                      key: ValueKey<String>('d$_reloadKey'),
                      future: client
                          .from('route_drivers')
                          .select(
                            'user_id, bus_index, profiles(email, full_name, role)',
                          )
                          .eq('route_id', widget.routeId),
                      builder: (context, dSnap) {
                        if (!dSnap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final list = dSnap.data!;
                        if (list.isEmpty) {
                          return const Text('Nenhum motorista atribuído.');
                        }
                        return Column(
                          children: list.map((row) {
                            final m = row as Map<String, dynamic>;
                            final p = m['profiles'];
                            final email = p is Map
                                ? p['email'] as String?
                                : null;
                            final bus = m['bus_index'];
                            return ListTile(
                              dense: true,
                              title: Text(email ?? m['user_id'].toString()),
                              subtitle: Text('Ônibus $bus'),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  await client
                                      .from('route_drivers')
                                      .delete()
                                      .match({
                                        'route_id': widget.routeId,
                                        'user_id': m['user_id'],
                                      });
                                  await _reload();
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _addDriver(context),
                      icon: const Icon(Icons.person_add),
                      label: const Text('Atribuir motorista'),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Alunos',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<dynamic>>(
                      key: ValueKey<String>('s$_reloadKey'),
                      future: client
                          .from('route_students')
                          .select('user_id, profiles(email, full_name, role)')
                          .eq('route_id', widget.routeId),
                      builder: (context, sSnap) {
                        if (!sSnap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final list = sSnap.data!;
                        if (list.isEmpty) {
                          return const Text('Nenhum aluno nesta rota.');
                        }
                        return Column(
                          children: list.map((row) {
                            final m = row as Map<String, dynamic>;
                            final p = m['profiles'];
                            final email = p is Map
                                ? p['email'] as String?
                                : null;
                            return ListTile(
                              dense: true,
                              title: Text(email ?? m['user_id'].toString()),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  await client
                                      .from('route_students')
                                      .delete()
                                      .match({
                                        'route_id': widget.routeId,
                                        'user_id': m['user_id'],
                                      });
                                  await _reload();
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _addStudent(context),
                      icon: const Icon(Icons.school),
                      label: const Text('Associar aluno'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addDriver(BuildContext context) async {
    if (_assigningDriver) return;
    final client = ref.read(supabaseClientProvider);
    List<Map<String, dynamic>> people;
    try {
      people = await ref.read(peopleListProvider.future);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          content: Text(
            'Não foi possível carregar a lista de pessoas.\n'
            '${formatGerenteError(e)}',
          ),
        ),
      );
      return;
    }
    final existing = await client
        .from('route_drivers')
        .select('user_id')
        .eq('route_id', widget.routeId);
    final taken = existing.map((e) => e['user_id'] as String).toSet();
    if (!context.mounted) return;

    var includeStudents = false;
    List<Map<String, dynamic>> listForDialog() => peopleForDriverPicker(
      people,
      includeStudentAccounts: includeStudents,
      takenUserIds: taken,
    );

    var candidates = listForDialog();
    if (candidates.isEmpty) {
      includeStudents = true;
      candidates = listForDialog();
    }
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não há utilizadores livres nesta rota (ou todos são gerentes).',
          ),
        ),
      );
      return;
    }
    String? uid = candidates.first['id'] as String;
    int bus = 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          candidates = peopleForDriverPicker(
            people,
            includeStudentAccounts: includeStudents,
            takenUserIds: taken,
          );
          if (uid != null &&
              candidates.every((p) => (p['id'] as String?) != uid)) {
            uid = candidates.isNotEmpty
                ? candidates.first['id'] as String?
                : null;
          }
          return AlertDialog(
            title: const Text('Motorista'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Incluir contas “student”'),
                  subtitle: const Text('Por defeito só driver / both.'),
                  value: includeStudents,
                  onChanged: (v) => setS(() {
                    includeStudents = v;
                    final nl = peopleForDriverPicker(
                      people,
                      includeStudentAccounts: includeStudents,
                      takenUserIds: taken,
                    );
                    uid = nl.isNotEmpty ? nl.first['id'] as String? : null;
                  }),
                ),
                if (candidates.isEmpty)
                  const Text('Nenhuma pessoa disponível.')
                else
                  DropdownButtonFormField<String>(
                    value: uid,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Utilizador'),
                    items: [
                      for (final p in candidates)
                        DropdownMenuItem(
                          value: p['id'] as String,
                          child: Text(
                            personOptionLabel(p),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setS(() => uid = v),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: bus,
                  decoration: const InputDecoration(labelText: 'Ônibus'),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('1')),
                    DropdownMenuItem(value: 2, child: Text('2')),
                  ],
                  onChanged: (v) => setS(() => bus = v ?? 1),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: candidates.isEmpty || uid == null
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || uid == null) return;
    final driverId = uid!;
    try {
      if (!context.mounted) return;
      setState(() => _assigningDriver = true);
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const AlertDialog(
          content: Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Expanded(child: Text('Atribuindo motorista…')),
            ],
          ),
        ),
      );
      final res = await client.functions.invoke(
        'admin-assign-driver-route',
        body: {
          'route_id': widget.routeId,
          'user_id': driverId,
          'bus_index': bus,
        },
      );
      if (res.status != 200) {
        final data = res.data;
        final msg = data is Map && data['error'] != null
            ? data['error']
            : 'status=${res.status}';
        throw Exception(msg);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${formatGerenteError(e)}')),
        );
      }
      return;
    } finally {
      if (mounted) {
        Navigator.of(this.context, rootNavigator: true).maybePop();
        setState(() => _assigningDriver = false);
      }
    }
    await _reload();
  }

  Future<void> _addStudent(BuildContext context) async {
    final client = ref.read(supabaseClientProvider);
    final people = await ref.read(peopleListProvider.future);
    final existing = await client
        .from('route_students')
        .select('user_id')
        .eq('route_id', widget.routeId);
    final taken = existing.map((e) => e['user_id']).toSet();
    final candidates = people.where((p) {
      final role = p['role'] as String?;
      final okRole = role == 'student' || role == 'both';
      return okRole && !taken.contains(p['id']);
    }).toList();
    if (!context.mounted) return;
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não há alunos disponíveis (student/both) livres.'),
        ),
      );
      return;
    }
    String? uid = candidates.first['id'] as String;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aluno'),
        content: DropdownButtonFormField<String>(
          value: uid,
          decoration: const InputDecoration(labelText: 'Utilizador'),
          items: candidates
              .map(
                (p) => DropdownMenuItem(
                  value: p['id'] as String,
                  child: Text(p['email'] as String? ?? ''),
                ),
              )
              .toList(),
          onChanged: (v) => uid = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true || uid == null) return;
    final studentId = uid!;
    try {
      // Um aluno só pode ter uma rota no app (igual à edge admin-assign-student-route).
      await client.from('route_students').delete().eq('user_id', studentId);
      await client.from('route_students').insert({
        'route_id': widget.routeId,
        'user_id': studentId,
      });
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${formatGerenteError(e)}')),
        );
      }
      return;
    }
    await _reload();
  }

  Future<void> _sendNotificationDialog(
    BuildContext context, {
    bool onlyStudents = false,
    bool onlyDrivers = false,
  }) async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final audienceLabel = onlyStudents
        ? 'Alunos da rota'
        : onlyDrivers
        ? 'Motoristas da rota'
        : 'Todos da rota (alunos + motoristas)';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo aviso'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Para: $audienceLabel',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Título',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mensagem',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final title = titleCtrl.text.trim();
    final body = bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) return;

    final client = ref.read(supabaseClientProvider);
    try {
      final targetIds = <String>{};
      if (!onlyDrivers) {
        final students = await client
            .from('route_students')
            .select('user_id')
            .eq('route_id', widget.routeId);
        targetIds.addAll((students as List).map((e) => e['user_id'] as String));
      }
      if (!onlyStudents) {
        final drivers = await client
            .from('route_drivers')
            .select('user_id')
            .eq('route_id', widget.routeId);
        targetIds.addAll((drivers as List).map((e) => e['user_id'] as String));
      }
      if (targetIds.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nenhum destinatário encontrado nesta rota.'),
            ),
          );
        }
        return;
      }
      final rows = targetIds
          .map((uid) => {'user_id': uid, 'title': title, 'body': body})
          .toList();
      await client.from('app_notifications').insert(rows);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Aviso enviado a ${rows.length} destinatário(s) ($audienceLabel).',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${formatGerenteError(e)}')),
        );
      }
    }
  }
}

class _RouteSchoolSection extends ConsumerStatefulWidget {
  const _RouteSchoolSection({
    required this.routeId,
    required this.initialLat,
    required this.initialLng,
    required this.onSaved,
  });

  final String routeId;
  final num? initialLat;
  final num? initialLng;
  final VoidCallback onSaved;

  @override
  ConsumerState<_RouteSchoolSection> createState() =>
      _RouteSchoolSectionState();
}

class _RouteSchoolSectionState extends ConsumerState<_RouteSchoolSection> {
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _latCtrl = TextEditingController(text: widget.initialLat?.toString() ?? '');
    _lngCtrl = TextEditingController(text: widget.initialLng?.toString() ?? '');
  }

  @override
  void didUpdateWidget(covariant _RouteSchoolSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLat != widget.initialLat) {
      _latCtrl.text = widget.initialLat?.toString() ?? '';
    }
    if (oldWidget.initialLng != widget.initialLng) {
      _lngCtrl.text = widget.initialLng?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final lat = double.tryParse(_latCtrl.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngCtrl.text.trim().replaceAll(',', '.'));
    if (lat == null || lng == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Indique latitude e longitude válidas (ex.: -23.5, -46.6).',
            ),
          ),
        );
      }
      return;
    }
    setState(() => _saving = true);
    final client = ref.read(supabaseClientProvider);
    try {
      await client
          .from('routes')
          .update({'school_lat': lat, 'school_lng': lng})
          .eq('id', widget.routeId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Coordenadas da escola guardadas.')),
        );
      }
      widget.onSaved();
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Escola (mapa)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Usado no app do aluno para estimar o tempo da paragem até à escola.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text('Guardar coordenadas'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteLotacaoBlock extends ConsumerStatefulWidget {
  const _RouteLotacaoBlock({
    super.key,
    required this.routeId,
    required this.capacity,
  });

  final String routeId;
  final int capacity;

  @override
  ConsumerState<_RouteLotacaoBlock> createState() => _RouteLotacaoBlockState();
}

class _RouteLotacaoBlockState extends ConsumerState<_RouteLotacaoBlock> {
  int _yes = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _busy = true);
    final client = ref.read(supabaseClientProvider);
    try {
      final sess = await client
          .from('presence_sessions')
          .select('id')
          .eq('route_id', widget.routeId)
          .isFilter('closed_at', null)
          .order('started_at', ascending: false)
          .limit(1)
          .maybeSingle();
      final sessionId = sess?['id'] as String?;
      if (sessionId != null) {
        final rows = await client
            .from('presence_answers')
            .select('student_id')
            .eq('session_id', sessionId)
            .eq('answer', true);
        _yes = (rows as List).length;
      } else {
        _yes = 0;
      }
    } catch (_) {
      /* rede */
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _qtAlunos() async {
    final client = ref.read(supabaseClientProvider);
    final driverRow = await client
        .from('route_drivers')
        .select('user_id')
        .eq('route_id', widget.routeId)
        .eq('bus_index', 1)
        .maybeSingle();
    if (driverRow == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Atribua um motorista ao ônibus 1 para iniciar a contagem.',
            ),
          ),
        );
      }
      return;
    }
    final driverId = driverRow['user_id'] as String;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await client.from('presence_sessions').insert({
        'route_id': widget.routeId,
        'driver_id': driverId,
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('“Você vai hoje?” enviado aos alunos.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${formatGerenteError(e)}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: _busy ? null : _qtAlunos,
          icon: const Icon(Icons.groups),
          label: const Text('Qt Alunos'),
        ),
        const SizedBox(height: 8),
        Text(
          'Respostas “sim”: $_yes / ${widget.capacity}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}
