// IMPORTS ESSENCIAIS DO APP GERENTE
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/gerente_error_format.dart';
import '../core/person_option_label.dart';
import '../providers/auth_providers.dart';
import '../providers/manager_data.dart';
import '../widgets/astug_header.dart';

/// TELA DE GERENCIAMENTO DE ROTAS (cartão tipo "rota de hoje")
///
/// Nova linha só grava dados da rota e paradas; motoristas ficam apenas em cada cartão já criado.
class RoutesListScreen extends ConsumerStatefulWidget {
  const RoutesListScreen({super.key});

  @override
  ConsumerState<RoutesListScreen> createState() => _RoutesListScreenState();
}

class _RoutesListScreenState extends ConsumerState<RoutesListScreen> {
  final _nameCtrl = TextEditingController();
  final _departureCtrl = TextEditingController();
  final _capCtrl = TextEditingController(text: '45');
  final _paradasCtrl = TextEditingController();

  bool _saving = false;
  String? _formItinerarioId;
  String? _filterItinerarioId;
  String? _vehicleKind;
  bool _assigningDriver = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _departureCtrl.dispose();
    _capCtrl.dispose();
    _paradasCtrl.dispose();
    super.dispose();
  }

  Future<void> _createRoute() async {
    final client = ref.read(supabaseClientProvider);
    final name = _nameCtrl.text.trim();
    final departure = _departureCtrl.text.trim();
    final cap = int.tryParse(_capCtrl.text.trim()) ?? 45;

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o nome da linha/rota.')),
      );
      return;
    }
    if (_formItinerarioId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione o itinerário.')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final cityId =
          await ensureCityByName(client, kRoutesInternalCityPlaceholder);

      final exists = await client
          .from('routes')
          .select('id')
          .eq('itinerario_id', _formItinerarioId!)
          .ilike('name', name)
          .maybeSingle();
      if (exists != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Já existe uma linha com este nome neste itinerário.',
              ),
            ),
          );
        }
        return;
      }

      final row = <String, dynamic>{
        'city_id': cityId,
        'name': name,
        'capacity': cap,
        'itinerario_id': _formItinerarioId,
      };
      if (departure.isNotEmpty) row['departure_display'] = departure;
      if (_vehicleKind != null) row['vehicle_kind'] = _vehicleKind;

      final inserted =
          await client.from('routes').insert(row).select('id').single();
      final routeId = inserted['id'] as String;

      final lines = _paradasCtrl.text
          .split(RegExp(r'[\r\n]+'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (lines.isNotEmpty) {
        final batch = [
          for (var i = 0; i < lines.length; i++)
            {'route_id': routeId, 'sort_order': i, 'nome': lines[i]},
        ];
        await client.from('route_paradas').insert(batch);
      }

      if (mounted) {
        _nameCtrl.clear();
        _departureCtrl.clear();
        _capCtrl.text = '45';
        _paradasCtrl.clear();
        setState(() {
          _formItinerarioId = null;
          _vehicleKind = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Linha criada. Atribua motoristas ao expandir o cartão.')),
        );
      }
      ref.invalidate(routesListProvider);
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

  Future<void> _switchDriver(
    String routeId,
    int busIndex,
  ) async {
    if (_assigningDriver) return;
    List<Map<String, dynamic>> people;
    try {
      people = await ref.read(peopleListProvider.future);
    } catch (e) {
      if (!mounted) return;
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
    if (!mounted) return;

    final list = peopleForDriverPicker(
      people,
      includeStudentAccounts: false,
    );
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhum motorista (papel driver/both). Crie ou edite em Pessoas.',
          ),
        ),
      );
      return;
    }

    String? selected = list.first['id'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final curList = peopleForDriverPicker(
            people,
            includeStudentAccounts: false,
          );
          if (selected != null &&
              curList.every((p) => (p['id'] as String?) != selected)) {
            selected =
                curList.isNotEmpty ? curList.first['id'] as String? : null;
          }
          return AlertDialog(
            title: Text('Motorista ônibus $busIndex'),
            content: curList.isEmpty
                ? const Text('Nenhuma pessoa disponível.')
                : DropdownButtonFormField<String>(
                    value: selected,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Utilizador'),
                    items: [
                      for (final p in curList)
                        DropdownMenuItem(
                          value: p['id'] as String,
                          child: Text(
                            personOptionLabel(p),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setS(() => selected = v),
                  ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: curList.isEmpty || selected == null
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || selected == null) return;
    final userId = selected!;

    final client = ref.read(supabaseClientProvider);
    try {
      if (!mounted) return;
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
          'route_id': routeId,
          'user_id': userId,
          'bus_index': busIndex,
        },
      );
      if (res.status != 200) {
        final data = res.data;
        final msg = data is Map && data['error'] != null
            ? data['error']
            : 'status=${res.status}';
        throw Exception(msg);
      }
      ref.invalidate(routesListProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${formatGerenteError(e)}')),
        );
      }
    } finally {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
        setState(() => _assigningDriver = false);
      }
    }
  }

  Future<void> _deleteRoute(String routeId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar rota?'),
        content:
            const Text('Alunos, motoristas, paradas e vínculos serão afetados.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(supabaseClientProvider)
          .from('routes')
          .delete()
          .eq('id', routeId);
      ref.invalidate(routesListProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${formatGerenteError(e)}')),
        );
      }
    }
  }

  AstugHeader _header() => AstugHeader(
        subtitle: 'Gestão de rotas',
        onAvatarTap: () => showAstugAvatarPlaceholder(context),
      );

  @override
  Widget build(BuildContext context) {
    final routesAsync = ref.watch(routesListProvider);
    final peopleAsync = ref.watch(peopleListProvider);
    final itinerariosAsync = ref.watch(itinerariosListProvider);

    final itinerarios = itinerariosAsync.maybeWhen(
      data: (rows) => rows,
      orElse: () => const <Map<String, dynamic>>[],
    );

    return Scaffold(
      body: Column(
        children: [
          _header(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Nova linha / trecho',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nome da linha (ex.: Igor, Centro-Norte)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: _formItinerarioId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Itinerário *',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final it in itinerarios)
                              DropdownMenuItem(
                                value: it['id'] as String,
                                child: Text(it['nome'] as String? ?? ''),
                              ),
                          ],
                          onChanged: itinerarios.isEmpty
                              ? null
                              : (v) => setState(() => _formItinerarioId = v),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _departureCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Saída (ex.: 18H ou 17H40)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          value: _vehicleKind,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Tipo de transporte',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Não especificado'),
                            ),
                            const DropdownMenuItem<String?>(
                              value: 'bus',
                              child: Text('Ônibus'),
                            ),
                            const DropdownMenuItem<String?>(
                              value: 'van',
                              child: Text('Transporte tipo van / passageiros'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _vehicleKind = v),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _capCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Lotação',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _paradasCtrl,
                          keyboardType: TextInputType.multiline,
                          maxLines: 5,
                          decoration: const InputDecoration(
                            labelText: 'Paradas (uma por linha)',
                            hintText:
                                'Ex.: Carne de Vaca\nSão Lourenço\nEscola …',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        if (peopleAsync.hasError)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Material(
                              color: Theme.of(context).colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Lista de pessoas indisponível (Edge '
                                      'Function admin-list-profiles ou papel '
                                      'manager). '
                                      '${formatGerenteError(peopleAsync.error!)}',
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          ref.invalidate(peopleListProvider),
                                      child: const Text('Tentar outra vez'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: (_saving || itinerarios.isEmpty)
                              ? null
                              : _createRoute,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.add),
                          label: const Text('Criar linha'),
                        ),
                        if (itinerarios.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Nenhum itinerário na base — aplique migrações e '
                              'adicione registos na tabela itinerarios.',
                              style: TextStyle(
                                color:
                                    Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (peopleAsync.hasError)
                  ListTile(
                    leading: const Icon(Icons.error_outline),
                    title: Text('Pessoas: ${peopleAsync.error}'),
                    trailing: TextButton(
                      onPressed: () => ref.invalidate(peopleListProvider),
                      child: const Text('Repetir'),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        'Linhas existentes',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (itinerarios.isNotEmpty)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<String?>(
                              value: _filterItinerarioId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Filtrar lista (opcional)',
                                border: OutlineInputBorder(),
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Todas (só o que vês aqui)'),
                                ),
                                for (final it in itinerarios)
                                  DropdownMenuItem<String?>(
                                    value: it['id'] as String,
                                    child: Text(
                                      it['nome'] as String? ?? '',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _filterItinerarioId = v),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Este “Todas” só filtra a lista em ecrã. '
                                'Cada linha continua registada no seu itinerário '
                                'na base de dados.',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                routesAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Erro: ${formatGerenteError(e)}'),
                  ),
                  data: (rows) {
                    final filtered = _filterItinerarioId == null
                        ? rows
                        : rows
                            .where(
                              (r) => r['itinerario_id'] == _filterItinerarioId,
                            )
                            .toList();
                    if (filtered.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: Text('Nenhuma linha ainda.')),
                      );
                    }
                    return Column(
                      children: [
                        for (final r in filtered)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _RouteTile(
                              route: r,
                              onSwitchDriver: (busIndex) => _switchDriver(
                                r['id'] as String,
                                busIndex,
                              ),
                              onDelete: () => _deleteRoute(r['id'] as String),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<Map<String, dynamic>> _paradasSorted(Map<String, dynamic> route) {
  final raw = route['route_paradas'];
  if (raw is! List) return [];
  final list = List<Map<String, dynamic>>.from(
    raw.map((e) => Map<String, dynamic>.from(e as Map)),
  );
  list.sort(
    (a, b) => (a['sort_order'] as num? ?? 0).compareTo(
      b['sort_order'] as num? ?? 0,
    ),
  );
  return list;
}

class _RouteTile extends ConsumerWidget {
  const _RouteTile({
    required this.route,
    required this.onSwitchDriver,
    required this.onDelete,
  });

  final Map<String, dynamic> route;
  final void Function(int busIndex) onSwitchDriver;
  final VoidCallback onDelete;

  IconData _headerIcon(String? vk) =>
      vk == 'van' ? Icons.person_outline : Icons.directions_bus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(supabaseClientProvider);
    final scheme = Theme.of(context).colorScheme;
    final nome = route['name'] as String? ?? '';
    final dep =
        route['departure_display'] as String?;
    final cap = route['capacity'];
    final it = route['itinerarios'];
    final itinerarioNome = it is Map ? it['nome'] as String? : null;
    final vk = route['vehicle_kind'] as String?;

    final paradas = _paradasSorted(route);
    final titleLine = [
      nome,
      if (dep != null && dep.isNotEmpty) '• SAÍDA $dep'
    ].join(' ').trim();

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: scheme.primary,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.onPrimary.withOpacity(0.18),
                    child: Icon(
                      _headerIcon(vk),
                      color: scheme.onPrimary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titleLine,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: scheme.onPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        if (itinerarioNome != null)
                          Text(
                            itinerarioNome,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: scheme.onPrimary
                                              .withOpacity(0.92),
                                    ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '$cap lug.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimary.withOpacity(0.9),
                        ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: paradas.isEmpty
                ? Text(
                    'Sem paradas definidas.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final p in paradas)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.place_outlined,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(p['nome'] as String? ?? ''),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          ExpansionTile(
            leading: Icon(Icons.settings_suggest, color: scheme.primary),
            title: const Text('Motoristas e opções'),
            children: [
              FutureBuilder<List<dynamic>>(
                future: client
                    .from('route_drivers')
                    .select('bus_index, user_id, profiles(email)')
                    .eq('route_id', route['id']),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final list = List<Map<String, dynamic>>.from(snap.data!);
                  final bus1 = list.firstWhere(
                    (e) => e['bus_index'] == 1,
                    orElse: () => {},
                  );
                  final bus2 = list.firstWhere(
                    (e) => e['bus_index'] == 2,
                    orElse: () => {},
                  );
                  return Column(
                    children: [
                      _busRow(context, 1, bus1, onSwitchDriver),
                      _busRow(context, 2, bus2, onSwitchDriver),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            const Spacer(),
                            TextButton.icon(
                              onPressed: onDelete,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Apagar linha'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _busRow(
    BuildContext context,
    int busIndex,
    Map<String, dynamic> row,
    void Function(int i) onSwitch,
  ) {
    final hasDriver = row.isNotEmpty;
    final email = hasDriver
        ? ((row['profiles'] as Map?)?['email'] as String?) ?? row['user_id']
        : null;
    return ListTile(
      leading: Icon(
        Icons.directions_bus,
        color: hasDriver
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).disabledColor,
      ),
      title: Text('Ônibus $busIndex'),
      subtitle: Text(hasDriver ? email.toString() : 'Sem motorista'),
      trailing: TextButton(
        onPressed: () => onSwitch(busIndex),
        child: Text(hasDriver ? 'Trocar' : 'Atribuir'),
      ),
    );
  }
}
