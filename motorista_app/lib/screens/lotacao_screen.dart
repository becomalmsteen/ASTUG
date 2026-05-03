import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/auth_providers.dart';
import '../widgets/driver_avatar_menu.dart';

class LotacaoScreen extends ConsumerStatefulWidget {
  const LotacaoScreen({super.key});

  @override
  ConsumerState<LotacaoScreen> createState() => _LotacaoScreenState();
}

class _LotacaoScreenState extends ConsumerState<LotacaoScreen> {
  String? _sessionId;
  int _yes = 0;
  bool _busy = false;
  String? _lastRouteLoaded;
  int _capacity = 48;

  Future<void> _load(String routeId) async {
    if (mounted) setState(() => _busy = true);
    final client = Supabase.instance.client;
    try {
      // Capacidade da rota (se existir); fallback 48 lugares.
      try {
        final r = await client
            .from('routes')
            .select('capacity')
            .eq('id', routeId)
            .maybeSingle();
        final cap = (r?['capacity'] as num?)?.toInt();
        if (cap != null && cap > 0) _capacity = cap;
      } catch (_) {}

      final sess = await client
          .from('presence_sessions')
          .select('id')
          .eq('route_id', routeId)
          .isFilter('closed_at', null)
          .order('started_at', ascending: false)
          .limit(1)
          .maybeSingle();
      _sessionId = sess?['id'] as String?;
      if (_sessionId != null) {
        final rows = await client
            .from('presence_answers')
            .select('student_id')
            .eq('session_id', _sessionId!)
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

  Future<void> _qtAlunos(String routeId) async {
    if (mounted) setState(() => _busy = true);
    final client = Supabase.instance.client;
    try {
      final res = await client.functions.invoke(
        'driver-start-presence-session',
        body: {'route_id': routeId},
      );
      if (res.status != 200) {
        throw Exception(res.data ?? 'status=${res.status}');
      }
      await _load(routeId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Presença iniciada. Aviso enviado aos alunos.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Widget _buildGrid(int capacity, int filled) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 9,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: capacity,
      itemBuilder: (context, i) {
        final isFilled = i < filled;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: isFilled ? Colors.green : Colors.grey.shade300,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.black26),
          ),
          child: Center(
            child: Text(
              '${i + 1}',
              style: TextStyle(
                color: isFilled ? Colors.white : Colors.black54,
                fontSize: 12,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _shell({
    required Widget child,
    required String? notice,
    required VoidCallback? onQt,
    required int yes,
  }) {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AstugHeader(
            subtitle: 'Lotação',
            initials: 'MT',
            onAvatarTap: () => showDriverAvatarMenu(context),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                        if (notice != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color:
                            Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(notice, textAlign: TextAlign.center),
                    ),
                  FilledButton.icon(
                    onPressed: onQt,
                    icon: const Icon(Icons.groups),
                    label: const Text('Qt Alunos'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Respostas “sim”: $yes / $_capacity',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = Supabase.instance.client.auth.currentSession != null;
    if (!loggedIn) {
      return _shell(
        notice: 'Pré-visualização (sem login).',
        onQt: null,
        yes: 0,
        child: _buildGrid(45, 0),
      );
    }

    final routeAsync = ref.watch(myRouteIdProvider);
    return routeAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (routeId) {
        if (routeId == null) {
          return _shell(
            notice: 'Sem rota atribuída ao motorista.',
            onQt: null,
            yes: 0,
            child: _buildGrid(_capacity, 0),
          );
        }
        if (_lastRouteLoaded != routeId) {
          _lastRouteLoaded = routeId;
          Future.microtask(() => _load(routeId));
        }
        return _shell(
          notice: null,
          onQt: _busy ? null : () => _qtAlunos(routeId),
          yes: _yes,
          child: _busy
              ? const Center(child: CircularProgressIndicator())
              : _buildGrid(_capacity, _yes),
        );
      },
    );
  }
}
