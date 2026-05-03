import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dev_preview_flags.dart';
import '../providers/auth_providers.dart';
import 'access_denied_screen.dart';

class ManagerAuthGate extends ConsumerWidget {
  const ManagerAuthGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kSkipAuthForUiPreview) return child;

    final profile = ref.watch(profileRowProvider);
    return profile.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        body: Center(child: Text('Erro ao carregar perfil: $e')),
      ),
      data: (row) {
        if (row == null || row['role'] != 'manager') {
          return const AccessDeniedScreen();
        }
        return child;
      },
    );
  }
}
