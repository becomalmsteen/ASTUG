import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/student_providers.dart';
import '../widgets/avatar_menu.dart';

class StudentChatScreen extends ConsumerStatefulWidget {
  const StudentChatScreen({super.key});

  @override
  ConsumerState<StudentChatScreen> createState() => _StudentChatScreenState();
}

class _StudentChatScreenState extends ConsumerState<StudentChatScreen> {
  final _ctrl = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  String? _lastRoute;

  // Mensagens locais usadas em modo de pré-visualização (sem login).
  final List<_LocalMsg> _localMsgs = [
    const _LocalMsg('Motorista', 'Bom dia, turma!'),
    const _LocalMsg('Aluno', 'Bom dia, vou hoje sim.'),
    const _LocalMsg('Motorista', 'Ok, encontro na parada.'),
  ];

  Future<void> _reload(String routeId) async {
    try {
      final rows = await Supabase.instance.client
          .from('chat_messages')
          .select()
          .eq('route_id', routeId)
          .eq('channel', 'student_driver')
          .order('created_at', ascending: true)
          .limit(100);
      if (mounted) {
        setState(() => _items = List<Map<String, dynamic>>.from(rows as List));
      }
    } catch (e) {
      debugPrint('chat reload: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar mensagens: $e')),
        );
      }
    }
  }

  Future<void> _sendToSupabase(String routeId) async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('chat_messages').insert({
        'route_id': routeId,
        'from_user_id': uid,
        'channel': 'student_driver',
        'body': text,
      });
      _ctrl.clear();
      await _reload(routeId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao enviar: $e')));
      }
    }
  }

  void _sendLocal() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _localMsgs.add(_LocalMsg('Eu', text));
      _ctrl.clear();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = Supabase.instance.client.auth.currentSession != null;

    if (!loggedIn) {
      return _ChatShell(
        header: AstugHeader(
          subtitle: 'Chat do aluno',
          initials: 'AL',
          onAvatarTap: () => showStudentAvatarMenu(context),
        ),
        ctrl: _ctrl,
        onSend: _sendLocal,
        notice:
            'Pré-visualização (sem login): as mensagens ficam só neste aparelho.',
        children: [
          for (final m in _localMsgs)
            Card(
              child: ListTile(
                dense: true,
                title: Text(m.body),
                subtitle: Text(m.who),
              ),
            ),
        ],
      );
    }

    final routeAsync = ref.watch(myStudentRouteIdProvider);
    return routeAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        body: Column(
          children: [
            AstugHeader(
              subtitle: 'Chat do aluno',
              initials: 'AL',
              onAvatarTap: () => showStudentAvatarMenu(context),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Não foi possível carregar a rota:\n$e',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () =>
                            ref.invalidate(myStudentRouteIdProvider),
                        child: const Text('Tentar outra vez'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      data: (routeId) {
        if (routeId == null) {
          return _ChatShell(
            header: AstugHeader(
              subtitle: 'Chat do aluno',
              initials: 'AL',
              onAvatarTap: () => showStudentAvatarMenu(context),
            ),
            ctrl: _ctrl,
            onSend: null,
            notice: 'Sem rota atribuída ao aluno.',
            children: const [],
          );
        }
        if (_lastRoute != routeId) {
          _lastRoute = routeId;
          Future.microtask(() => _reload(routeId));
        }
        return _ChatShell(
          header: AstugHeader(
            subtitle: 'Chat do aluno',
            initials: 'AL',
            onAvatarTap: () => showStudentAvatarMenu(context),
          ),
          ctrl: _ctrl,
          onSend: () => _sendToSupabase(routeId),
          children: [
            for (final m in _items)
              Card(
                child: ListTile(
                  dense: true,
                  title: Text(m['body'] as String? ?? ''),
                  subtitle: Text('${m['created_at']}'),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LocalMsg {
  const _LocalMsg(this.who, this.body);
  final String who;
  final String body;
}

class _ChatShell extends StatelessWidget {
  const _ChatShell({
    required this.header,
    required this.ctrl,
    required this.onSend,
    required this.children,
    this.notice,
  });

  final AstugHeader header;
  final TextEditingController ctrl;
  final VoidCallback? onSend;
  final List<Widget> children;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          header,
          if (notice != null)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.secondaryContainer,
              padding: const EdgeInsets.all(8),
              child: Text(notice!, textAlign: TextAlign.center),
            ),
          Expanded(
            child: children.isEmpty
                ? const Center(child: Text('Sem mensagens ainda.'))
                : ListView(
                    padding: const EdgeInsets.all(8),
                    children: children,
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onSend?.call(),
                      decoration: const InputDecoration(
                        hintText: 'Mensagem…',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: onSend,
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(14),
                    ),
                    child: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
