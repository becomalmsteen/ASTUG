import 'dart:async';

import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/home_map_screen.dart';
import 'screens/login_screen.dart';
import 'screens/lotacao_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/shell_screen.dart';
import 'screens/chat_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final motoristaRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: kSkipAuthForUiPreview ? '/' : '/login',
    refreshListenable: GoRouterRefreshStream(
      Supabase.instance.client.auth.onAuthStateChange,
    ),
    redirect: (context, state) {
      if (kSkipAuthForUiPreview) return null;
      final loggedIn = Supabase.instance.client.auth.currentSession != null;
      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn && !atLogin) return '/login';
      if (loggedIn && atLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => ShellScreen(child: child),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: HomeMapScreen()),
          ),
          GoRoute(
            path: '/lotacao',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: LotacaoScreen()),
          ),
          GoRoute(
            path: '/chat-aluno',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ChatScreen(channel: ChatChannel.studentDriver),
            ),
          ),
          GoRoute(
            path: '/chat-motorista',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ChatScreen(channel: ChatChannel.driverCrew),
            ),
          ),
          GoRoute(
            path: '/notificacoes',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: NotificationsScreen()),
          ),
        ],
      ),
    ],
  );
});

class MotoristaApp extends ConsumerWidget {
  const MotoristaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(motoristaRouterProvider);
    return MaterialApp.router(
      title: 'ASTUG Motorista',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<AuthState> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<AuthState> _sub;
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
