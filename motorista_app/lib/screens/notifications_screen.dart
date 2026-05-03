import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/driver_avatar_menu.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _preview = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _preview = true;
          _rows = const [
            {'title': 'Boas-vindas', 'body': 'Exemplo de notificação.'},
            {
              'title': 'Lotação',
              'body': 'Há X aluno(s) para o ônibus de suporte.',
            },
          ];
        });
      }
      return;
    }
    try {
      final data = await Supabase.instance.client
          .from('app_notifications')
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(50);
      if (mounted) {
        setState(() {
          _rows = List<Map<String, dynamic>>.from(data as List);
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          AstugHeader(
            subtitle: 'Avisos',
            initials: 'MT',
            onAvatarTap: () => showDriverAvatarMenu(context),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _rows.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(child: Text('Sem notificações.')),
                            ],
                          )
                        : ListView(
                            children: [
                              if (_preview)
                                Container(
                                  width: double.infinity,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .secondaryContainer,
                                  padding: const EdgeInsets.all(8),
                                  child: const Text(
                                    'Pré-visualização (sem login): exemplos.',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              for (final n in _rows)
                                ListTile(
                                  title: Text(n['title'] as String? ?? ''),
                                  subtitle: Text(n['body'] as String? ?? ''),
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
