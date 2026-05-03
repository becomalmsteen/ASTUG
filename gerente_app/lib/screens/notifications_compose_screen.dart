import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../providers/manager_data.dart';
import '../widgets/astug_header.dart';

enum _UserKind { students, drivers, all }

class NotificationsComposeScreen extends ConsumerStatefulWidget {
  const NotificationsComposeScreen({super.key});

  @override
  ConsumerState<NotificationsComposeScreen> createState() =>
      _NotificationsComposeScreenState();
}

class _NotificationsComposeScreenState
    extends ConsumerState<NotificationsComposeScreen> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();

  _UserKind _kind = _UserKind.students;
  String? _routeId; // null = todas as rotas
  bool _sending = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  String _kindLabel(_UserKind k) {
    switch (k) {
      case _UserKind.students:
        return 'Alunos';
      case _UserKind.drivers:
        return 'Motoristas';
      case _UserKind.all:
        return 'Todos (alunos + motoristas)';
    }
  }

  Future<Set<String>> _resolveTargetIds() async {
    final client = ref.read(supabaseClientProvider);
    final out = <String>{};

    Future<void> addFromLink(
      String table,
      List<String> roles,
    ) async {
      if (_routeId != null) {
        final rows = await client
            .from(table)
            .select('user_id')
            .eq('route_id', _routeId!);
        out.addAll((rows as List).map((e) => e['user_id'] as String));
      } else {
        // Toda a plataforma, filtrada por papel.
        final rows = await client
            .from('profiles')
            .select('id')
            .inFilter('role', roles);
        out.addAll((rows as List).map((e) => e['id'] as String));
      }
    }

    switch (_kind) {
      case _UserKind.students:
        await addFromLink('route_students', const ['student', 'both']);
      case _UserKind.drivers:
        await addFromLink('route_drivers', const ['driver', 'both']);
      case _UserKind.all:
        await addFromLink('route_students', const ['student', 'both']);
        await addFromLink('route_drivers', const ['driver', 'both']);
    }
    return out;
  }

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha título e mensagem.')),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final ids = await _resolveTargetIds();
      if (ids.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nenhum destinatário para este filtro.'),
            ),
          );
        }
        return;
      }
      final rows = ids
          .map((uid) => {'user_id': uid, 'title': title, 'body': body})
          .toList();
      await ref
          .read(supabaseClientProvider)
          .from('app_notifications')
          .insert(rows);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Aviso enviado para ${rows.length} destinatário(s).',
            ),
          ),
        );
        _titleCtrl.clear();
        _bodyCtrl.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  AstugHeader _header() => AstugHeader(
        subtitle: 'Enviar aviso',
        onAvatarTap: () => showAstugAvatarPlaceholder(context),
      );

  @override
  Widget build(BuildContext context) {
    final routesAsync = ref.watch(routesListProvider);

    return Scaffold(
      body: Column(
        children: [
          _header(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Destinatários',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<_UserKind>(
                  value: _kind,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de utilizador',
                    border: OutlineInputBorder(),
                  ),
                  items: _UserKind.values
                      .map(
                        (k) => DropdownMenuItem(
                          value: k,
                          child: Text(_kindLabel(k)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _kind = v);
                  },
                ),
                const SizedBox(height: 12),
                routesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Erro ao listar rotas: $e'),
                  data: (rows) {
                    const kAll = '__all__';
                    final value = _routeId ?? kAll;
                    return DropdownButtonFormField<String>(
                      value: value,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Rota',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: kAll,
                          child: Text('Todas as rotas'),
                        ),
                        for (final r in rows)
                          DropdownMenuItem<String>(
                            value: r['id'] as String,
                            child: Text(
                              '${r['name']} · ${((r['cities'] as Map?)?['name']) ?? '—'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(
                        () => _routeId = (v == null || v == kAll) ? null : v,
                      ),
                    );
                  },
                ),
                const Divider(height: 32),
                Text(
                  'Mensagem',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Mensagem',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: const Text('Enviar aviso'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
