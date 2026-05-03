import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dev_preview_flags.dart';
import 'screens/login_screen.dart';
import 'screens/manager_auth_gate.dart';
import 'screens/manager_shell_screen.dart';
import 'screens/notifications_compose_screen.dart';
import 'screens/people_screen.dart';
import 'screens/report_screen.dart';
import 'screens/route_detail_screen.dart';
import 'screens/routes_list_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final gerenteRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: kSkipAuthForUiPreview ? '/rotas' : '/login',
    refreshListenable: GoRouterRefreshStream(
      Supabase.instance.client.auth.onAuthStateChange,
    ),
    redirect: (context, state) {
      if (kSkipAuthForUiPreview) return null;
      final loggedIn = Supabase.instance.client.auth.currentSession != null;
      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn && !atLogin) return '/login';
      if (loggedIn && atLogin) return '/rotas';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => ManagerAuthGate(
          child: ManagerShellScreen(child: child),
        ),
        routes: [
          GoRoute(
            path: '/rotas',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: RoutesListScreen()),
            routes: [
              GoRoute(
                path: ':rid',
                parentNavigatorKey: _rootNavigatorKey,
                pageBuilder: (context, state) {
                  final rid = state.pathParameters['rid']!;
                  return NoTransitionPage(
                    child: RouteDetailScreen(routeId: rid),
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: '/pessoas',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: PeopleScreen()),
          ),
          GoRoute(
            path: '/avisos',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: NotificationsComposeScreen()),
          ),
          GoRoute(
            path: '/relatorio',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ReportScreen()),
          ),
        ],
      ),
    ],
  );
});

class GerenteApp extends ConsumerWidget {
  const GerenteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(gerenteRouterProvider);
    return MaterialApp.router(
      title: 'ASTUG Gerente',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B5FD3)),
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
