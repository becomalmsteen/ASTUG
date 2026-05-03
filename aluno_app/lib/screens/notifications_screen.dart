import 'package:astug_core/astug_core.dart';
import 'package:astug_local/astug_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/avatar_menu.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _preview = false;
  bool _fromCache = false;
  Object? _loadError;
  final _dateFmt = DateFormat('dd/MM HH:mm');
  RealtimeChannel? _ch;
  String? _boundUid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _unsub() {
    if (_ch != null) {
      Supabase.instance.client.removeChannel(_ch!);
      _ch = null;
    }
  }

  void _subscribe(String uid) {
    if (_boundUid == uid && _ch != null) return;
    _unsub();
    _boundUid = uid;
    _ch = Supabase.instance.client
        .channel('notif_$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'app_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (_) => _load(),
        )
      ..subscribe();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _preview = true;
          _fromCache = false;
          _rows = const [
            {
              'title': 'Aviso do gerente',
              'body': 'A rota 1 terá saída antecipada amanhã.',
              'created_at': null,
            },
            {
              'title': 'Boas-vindas',
              'body': 'Exemplo de notificação (aparece quando logado).',
              'created_at': null,
            },
          ];
        });
      }
      return;
    }

    _subscribe(uid);

    final isar = astugLocalOrNull;
    if (isar != null && isar.isOpen) {
      try {
        final cached = await loadCachedNotifications(isar, uid);
        if (mounted && cached.isNotEmpty) {
          setState(() {
            _rows = cached.map(cachedNotificationToUiRow).toList();
            _fromCache = true;
          });
        }
      } catch (e) {
        debugPrint('cache notificações: $e');
      }
    }

    try {
      final data = await Supabase.instance.client
          .from('app_notifications')
          .select()
          .eq('user_id', uid)
          .isFilter('read_at', null)
          .order('created_at', ascending: false)
          .limit(100);
      final list = List<Map<String, dynamic>>.from(data as List);
      if (isar != null && isar.isOpen) {
        try {
          await mergeNotificationsFromRemote(isar, uid, list);
        } catch (e) {
          debugPrint('gravar cache notificações: $e');
        }
      }
      if (mounted) {
        setState(() {
          _rows = list;
          _loading = false;
          _fromCache = false;
          _loadError = null;
        });
      }
    } catch (e) {
      debugPrint('app_notifications: $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = e;
          if (_rows.isEmpty) _fromCache = false;
        });
      }
    }
  }

  String _formatWhen(dynamic v) {
    if (v == null) return '';
    try {
      return _dateFmt.format(DateTime.parse(v.toString()).toLocal());
    } catch (_) {
      return v.toString();
    }
  }

  String? _extractSessionId(String body) {
    final m = RegExp(r'#SID:([0-9a-fA-F-]{36})').firstMatch(body);
    return m?.group(1);
  }

  String _stripSessionToken(String body) {
    return body
        .replaceAll(RegExp(r'\n?\s*#SID:[0-9a-fA-F-]{36}\s*'), '')
        .replaceAll(RegExp(r'\n?\s*#ANS:(yes|no)\s*'), '')
        .trim();
  }

  Future<void> _answerPresence({
    required String notificationId,
    required String sessionId,
    required bool yes,
  }) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      // Remove da UI imediatamente (fica mais rápido/limpo).
      if (mounted) {
        setState(() => _rows = _rows.where((r) => r['id'] != notificationId).toList());
      }
      await Supabase.instance.client.from('presence_answers').upsert({
        'session_id': sessionId,
        'student_id': uid,
        'answer': yes,
        'answered_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'session_id,student_id');

      // Marca o aviso como lido e guarda a resposta no body (para auditoria).
      await Supabase.instance.client
          .from('app_notifications')
          .update({
            'read_at': DateTime.now().toUtc().toIso8601String(),
            'body': '${sessionId.isNotEmpty ? '' : ''}${yes ? 'OK: SIM' : 'OK: NÃO'}\n#SID:$sessionId\n#ANS:${yes ? 'yes' : 'no'}',
          })
          .eq('id', notificationId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OK — ${yes ? 'SIM' : 'NÃO'}')),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao responder: $e')),
        );
      }
    }
  }

  AstugHeader _header() => AstugHeader(
        subtitle: 'Avisos',
        initials: 'AL',
        onAvatarTap: () => showStudentAvatarMenu(context),
      );

  @override
  void dispose() {
    _unsub();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _header(),
          if (_loadError != null)
            MaterialBanner(
              content: Text('Erro ao atualizar: $_loadError'),
              actions: [
                TextButton(
                  onPressed: _load,
                  child: const Text('Tentar outra vez'),
                ),
              ],
            ),
          Expanded(
            child: _loading && _rows.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.all(8),
                      children: [
                        if (_preview)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .secondaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Pré-visualização (sem login): exemplos.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        if (_fromCache && _loadError != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .tertiaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'A mostrar última cópia guardada neste telemóvel.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        if (_rows.isEmpty && !_loading)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text('Sem avisos por enquanto.'),
                            ),
                          ),
                        for (final n in _rows)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const CircleAvatar(
                                        backgroundColor: kAstugBlue,
                                        child: Icon(
                                          Icons.campaign_outlined,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              n['title'] as String? ?? '',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _stripSessionToken(
                                                n['body'] as String? ?? '',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatWhen(n['created_at']),
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                                  Builder(builder: (ctx) {
                                    final title = (n['title'] as String?) ?? '';
                                    final id = (n['id'] as String?) ?? '';
                                    final body = (n['body'] as String?) ?? '';
                                    final sid = _extractSessionId(body);
                                    if (title != 'Você vai hoje?' ||
                                        id.isEmpty ||
                                        sid == null) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: FilledButton(
                                              onPressed: () => _answerPresence(
                                                notificationId: id,
                                                sessionId: sid,
                                                yes: true,
                                              ),
                                              style: FilledButton.styleFrom(
                                                backgroundColor: Colors.green,
                                                foregroundColor: Colors.white,
                                              ),
                                              child: const Text('Sim'),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: FilledButton(
                                              onPressed: () => _answerPresence(
                                                notificationId: id,
                                                sessionId: sid,
                                                yes: false,
                                              ),
                                              style: FilledButton.styleFrom(
                                                backgroundColor: Colors.red,
                                                foregroundColor: Colors.white,
                                              ),
                                              child: const Text('Não'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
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
