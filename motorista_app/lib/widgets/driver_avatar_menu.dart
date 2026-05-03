import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> showDriverAvatarMenu(BuildContext context) async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  String? fullName;

  if (user != null) {
    try {
      final profile = await client
          .from('profiles')
          .select('full_name')
          .eq('id', user.id)
          .maybeSingle();
      fullName = profile?['full_name'] as String?;
    } catch (_) {
      // Erro ao buscar profile, continua sem nome
    }
  }

  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Cabeçalho com informações do motorista
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.teal,
                  child: fullName != null && fullName.isNotEmpty
                      ? Text(
                          fullName.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : const Icon(
                          Icons.directions_bus,
                          color: Colors.white,
                          size: 32,
                        ),
                ),
                const SizedBox(height: 10),
                Text(
                  fullName ?? 'Motorista',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  user?.email ?? '',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Mudar foto (em breve)'),
            subtitle: const Text('Por enquanto é apenas um placeholder.'),
            onTap: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Função de foto ainda não implementada.'),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              'Sair',
              style: TextStyle(color: Colors.red),
            ),
            onTap: () async {
              Navigator.of(ctx).pop();
              await Supabase.instance.client.auth.signOut();
              if (context.mounted) context.go('/login');
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
