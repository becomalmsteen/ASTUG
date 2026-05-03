import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Escuta novas [presence_sessions] na rota e pergunta “Você vai hoje?”.
class PresencePromptListener extends StatefulWidget {
  const PresencePromptListener({
    super.key,
    required this.routeId,
  });

  final String routeId;

  @override
  State<PresencePromptListener> createState() => _PresencePromptListenerState();
}

class _PresencePromptListenerState extends State<PresencePromptListener> {
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant PresencePromptListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.routeId != widget.routeId) {
      _unsub();
      _subscribe();
    }
  }

  void _unsub() {
    if (_channel != null) {
      Supabase.instance.client.removeChannel(_channel!);
      _channel = null;
    }
  }

  void _subscribe() {
    final client = Supabase.instance.client;
    _channel = client
        .channel('presence_sess_${widget.routeId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'presence_sessions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'route_id',
            value: widget.routeId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            final sid = row['id'] as String?;
            if (sid == null || !mounted) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              SystemSound.play(SystemSoundType.alert);
              showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (ctx) => AlertDialog(
                  title: const Text('Você vai hoje?'),
                  content: const Text(
                    'O motorista iniciou a contagem de presença para esta viagem.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _answer(sid, false);
                      },
                      child: const Text('Não'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _answer(sid, true);
                      },
                      child: const Text('Sim'),
                    ),
                  ],
                ),
              );
            });
          },
        )
        ..subscribe();
  }

  Future<void> _answer(String sessionId, bool yes) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    await Supabase.instance.client.from('presence_answers').upsert({
      'session_id': sessionId,
      'student_id': uid,
      'answer': yes,
      'answered_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'session_id,student_id');
  }

  @override
  void dispose() {
    _unsub();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
