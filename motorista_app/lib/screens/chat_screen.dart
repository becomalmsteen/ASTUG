import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/auth_providers.dart';
import '../widgets/driver_avatar_menu.dart';

enum ChatChannel { studentDriver, driverCrew }

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.channel});

  final ChatChannel channel;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _items = [];
  String? _lastRouteLoaded;

  final List<_LocalMsg> _localMsgs = [
    const _LocalMsg('Motorista', 'Bom dia, equipe!'),
    const _LocalMsg('Aluno', 'Bom dia!'),
  ];

  String get _chName => widget.channel == ChatChannel.studentDriver
      ? 'student_driver'
      : 'driver_crew';

  String get _headerSubtitle => widget.channel == ChatChannel.studentDriver
      ? 'Chat com alunos'
      : 'Chat da equipe';

  Future<void> _sendToSupabase(String routeId) async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('chat_messages').insert({
        'route_id': routeId,
        'from_user_id': uid,
        'channel': _chName,
        'body': text,
      });
      _ctrl.clear();
      await _reload(routeId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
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

  Future<void> _reload(String routeId) async {
    try {
      final rows = await Supabase.instance.client
          .from('chat_messages')
          .select()
          .eq('route_id', routeId)
          .eq('channel', _chName)
          .order('created_at', ascending: true)
          .limit(100);
      if (mounted) {
        setState(() => _items = List<Map<String, dynamic>>.from(rows as List));
      }
    } catch (_) {
      /* rede */
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Widget _shell({
    required List<Widget> children,
    required VoidCallback? onSend,
    String? notice,
  }) {
    return Scaffold(
      body: Column(
        children: [
          AstugHeader(
            subtitle: _headerSubtitle,
            initials: 'MT',
            onAvatarTap: () => showDriverAvatarMenu(context),
          ),
          if (notice != null)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.secondaryContainer,
              padding: const EdgeInsets.all(8),
              child: Text(notice, textAlign: TextAlign.center),
            ),
          Expanded(
            child: children.isEmpty
                ? const Center(child: Text('Sem mensagens.'))
                : ListView(
                    controller: _scroll,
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
                      controller: _ctrl,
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

  @override
  Widget build(BuildContext context) {
    final loggedIn = Supabase.instance.client.auth.currentSession != null;
    if (!loggedIn) {
      return _shell(
        notice:
            'Pré-visualização (sem login): mensagens locais só neste aparelho.',
        onSend: _sendLocal,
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

    final routeAsync = ref.watch(myRouteIdProvider);
    return routeAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (routeId) {
        if (routeId == null) {
          return _shell(
            notice: 'Sem rota atribuída ao motorista.',
            onSend: null,
            children: const [],
          );
        }
        if (_lastRouteLoaded != routeId) {
          _lastRouteLoaded = routeId;
          Future.microtask(() => _reload(routeId));
        }
        return _shell(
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
