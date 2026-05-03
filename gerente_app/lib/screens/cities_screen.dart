import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../providers/manager_data.dart';
import '../widgets/astug_header.dart';

class CitiesScreen extends ConsumerWidget {
  const CitiesScreen({super.key});

  AstugHeader _header(BuildContext context) => AstugHeader(
        subtitle: 'Cidades',
        onAvatarTap: () => showAstugAvatarPlaceholder(context),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(citiesListProvider);
    return Scaffold(
      body: Column(
        children: [
          _header(context),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Erro: $e'),
                ),
              ),
              data: (rows) => rows.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Sem cidades ainda. Toque em "Cidade" para criar.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(8),
                      itemCount: rows.length,
                      itemBuilder: (context, i) {
                        final c = rows[i];
                        return Card(
                          child: ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.location_city),
                            ),
                            title: Text(c['name'] as String? ?? ''),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Cidade'),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nova cidade'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Nome',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final name = ctrl.text.trim();
    if (name.isEmpty) return;
    try {
      await ref
          .read(supabaseClientProvider)
          .from('cities')
          .insert({'name': name});
      ref.invalidate(citiesListProvider);
      ref.invalidate(routesListProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }
}
