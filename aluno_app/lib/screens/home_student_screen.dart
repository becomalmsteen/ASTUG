import 'dart:async';

import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/student_providers.dart';
import '../widgets/avatar_menu.dart';
import '../widgets/presence_prompt_listener.dart';
import '../widgets/student_eta_banner.dart';

class HomeStudentScreen extends ConsumerStatefulWidget {
  const HomeStudentScreen({super.key});

  @override
  ConsumerState<HomeStudentScreen> createState() => _HomeStudentScreenState();
}

class _HomeStudentScreenState extends ConsumerState<HomeStudentScreen> {
  int _busIndex = 1;
  List<Map<String, dynamic>> _rows = [];
  StreamSubscription<List<Map<String, dynamic>>>? _sub;
  String? _boundRoute;
  Timer? _busPollTimer;
  bool _permissionChecked = false;
  bool _locationGranted = false;
  bool _serviceEnabled = false;

  /// Extrai mensagem curta e amigável de um erro Supabase/Postgres.
  static String _friendlyError(Object err) {
    final raw = err.toString();
    // Erros de rede / timeout
    if (raw.contains('SocketException') ||
        raw.contains('Connection refused') ||
        raw.contains('Network is unreachable') ||
        raw.contains('Failed host lookup') ||
        raw.contains('connection to server')) {
      return 'Servidor indisponível. Verifica a tua ligação ou contacta o gerente.';
    }
    // Erro 401 – JWT expirado / chave errada
    if (raw.contains('401') || raw.contains('JWT')) {
      return 'Sessão expirada. Faz login novamente.';
    }
    // Erro 42P01 – tabela não existe
    if (raw.contains('42P01') || raw.contains('does not exist')) {
      return 'Tabela não encontrada no servidor (contacta o gerente).';
    }
    // Fallback: primeiros 120 caracteres
    return raw.length > 120 ? '${raw.substring(0, 120)}…' : raw;
  }

  MapController? _mapController;
  LatLng? _currentGps;
  bool _didInitialCenter = false;

  Map<String, dynamic>? get _busPos {
    for (final r in _rows) {
      if ((r['bus_index'] as num?)?.toInt() == _busIndex) {
        if (safeLatLngFromRow(r) != null) return r;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _ensureLocation();
  }

  Future<void> _ensureLocation() async {
    _serviceEnabled = await Geolocator.isLocationServiceEnabled();
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    _locationGranted =
        perm == LocationPermission.whileInUse ||
        perm == LocationPermission.always;
    if (mounted) setState(() => _permissionChecked = true);
    if (_locationGranted && _serviceEnabled) {
      _fetchInitialPosition();
    }
  }

  Future<void> _fetchInitialPosition() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        _currentGps = LatLng(last.latitude, last.longitude);
        _tryCenterOnGps();
      }
      final cur = await Geolocator.getCurrentPosition();
      _currentGps = LatLng(cur.latitude, cur.longitude);
      _tryCenterOnGps();
    } catch (_) {
      /* sem gps */
    }
  }

  void _tryCenterOnGps() {
    final gps = _currentGps;
    if (gps == null) return;
    if (_didInitialCenter) return;
    final bus = _busPos;
    if (bus != null) return;
    _mapController?.move(gps, 15);
    _didInitialCenter = true;
  }

  @override
  void dispose() {
    _busPollTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _fetchBusPositionsOnce(String routeId) async {
    try {
      final rows = await Supabase.instance.client
          .from('bus_positions')
          .select()
          .eq('route_id', routeId);
      if (!mounted) return;
      final raw = rows as List<dynamic>? ?? [];
      final list = raw
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(growable: false);
      setState(() => _rows = list);

      final p = _busPos;
      if (p != null && !_didInitialCenter) {
        final pt = safeLatLngFromRow(p);
        if (pt != null) {
          _mapController?.move(pt, 15);
          _didInitialCenter = true;
        }
      }
    } catch (_) {}
  }

  void _attachBusSubsIfNeeded(String? routeId) {
    final rid = routeId?.trim();
    final want = rid != null && rid.isNotEmpty;

    if (!want) {
      _busPollTimer?.cancel();
      _busPollTimer = null;
      _sub?.cancel();
      _sub = null;
      _boundRoute = null;
      if (_rows.isNotEmpty && mounted) setState(() => _rows = []);
      return;
    }

    final same =
        _boundRoute == rid && _sub != null && _busPollTimer != null;
    if (same) return;

    _busPollTimer?.cancel();
    _sub?.cancel();

    _boundRoute = rid;
    unawaited(Future<void>(() async {
      if (mounted && _boundRoute == rid) {
        await _fetchBusPositionsOnce(rid);
      }
    }));

    _sub = Supabase.instance.client
        .from('bus_positions')
        .stream(primaryKey: ['route_id', 'bus_index'])
        .eq('route_id', rid)
        .listen((rows) {
          if (!mounted) return;
          setState(() => _rows = List<Map<String, dynamic>>.from(rows));

          final p = _busPos;
          if (p != null && !_didInitialCenter) {
            final pt = safeLatLngFromRow(p);
            if (pt != null) {
              _mapController?.move(pt, 15);
              _didInitialCenter = true;
            }
          }
        });

    _busPollTimer = Timer.periodic(const Duration(seconds: 14), (_) {
      if (!mounted || _boundRoute != rid) return;
      _fetchBusPositionsOnce(rid);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_permissionChecked) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final loggedIn = Supabase.instance.client.auth.currentSession != null;
    final routeAsync = loggedIn
        ? ref.watch(myStudentRouteIdProvider)
        : const AsyncValue<String?>.data(null);

    final routeId = routeAsync.maybeWhen(data: (v) => v, orElse: () => null);
    final routeLoading = routeAsync.isLoading;
    final routeErr = routeAsync.hasError ? routeAsync.error! : null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _attachBusSubsIfNeeded(loggedIn ? routeId : null);
    });

    final stopAsync = loggedIn
        ? ref.watch(myStudentStopProvider)
        : const AsyncValue<LatLng?>.data(null);
    final schoolAsync = loggedIn
        ? ref.watch(myStudentRouteSchoolProvider)
        : const AsyncValue<LatLng?>.data(null);

    final busRow = _busPos;
    final busPoint = busRow == null ? null : safeLatLngFromRow(busRow);
    final center = busPoint ?? _currentGps ?? const LatLng(-14.235, -51.9253);
    final initialZoom = busPoint != null
        ? 15.0
        : (_currentGps != null ? 14.0 : 4.0);

    return Stack(
      children: [
        Scaffold(
          body: Column(
            children: [
              AstugHeader(
                subtitle: 'Aluno · Ônibus $_busIndex',
                initials: 'AL',
                onAvatarTap: () => showStudentAvatarMenu(context),
                actions: [
                  DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _busIndex,
                      dropdownColor: Colors.white,
                      iconEnabledColor: Colors.white,
                      style: const TextStyle(color: Colors.white),
                      selectedItemBuilder: (ctx) => const [
                        Center(
                          child: Text(
                            'Ônibus 1',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        Center(
                          child: Text(
                            'Ônibus 2',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                      items: const [
                        DropdownMenuItem(
                          value: 1,
                          child: Text(
                            'Ônibus 1',
                            style: TextStyle(color: Colors.black),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 2,
                          child: Text(
                            'Ônibus 2',
                            style: TextStyle(color: Colors.black),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _busIndex = v);
                      },
                    ),
                  ),
                ],
              ),
              if (!_serviceEnabled || !_locationGranted)
                _LocationBanner(
                  serviceEnabled: _serviceEnabled,
                  onFix: () async {
                    if (!_serviceEnabled) {
                      await Geolocator.openLocationSettings();
                    } else {
                      await Geolocator.openAppSettings();
                    }
                    await _ensureLocation();
                  },
                ),
              if (routeLoading) const LinearProgressIndicator(minHeight: 2),
              if (routeErr != null)
                MaterialBanner(
                  leading: const Icon(Icons.cloud_off, color: Colors.orange),
                  content: Text(
                    _friendlyError(routeErr),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => ref.invalidate(myStudentRouteIdProvider),
                      child: const Text('Tentar outra vez'),
                    ),
                  ],
                ),
              if (!loggedIn)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text(
                    'Sem login: a mostrar só o mapa. Faça login para ver o ônibus em tempo real.',
                    textAlign: TextAlign.center,
                  ),
                )
              // routeId null sem routeErr: não há linha em route_students para
              // este user_id (gerente ainda não associou o aluno à rota).
              else if (!routeLoading && routeErr == null && routeId == null)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text(
                    'Nenhuma rota atribuída ao aluno. Contacte o gerente.',
                    textAlign: TextAlign.center,
                  ),
                ),
              if (loggedIn && stopAsync.hasError && stopAsync.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Paragem: ${stopAsync.error}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              if (loggedIn && schoolAsync.hasError && schoolAsync.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Escola (mapa): ${schoolAsync.error}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              StudentEtaBanner(
                busPoint: busPoint,
                stopPoint: stopAsync.maybeWhen(
                  data: (v) => v,
                  orElse: () => null,
                ),
                schoolPoint: schoolAsync.maybeWhen(
                  data: (v) => v,
                  orElse: () => null,
                ),
              ),
              Expanded(
                child: AstugMap(
                  initialCenter: center,
                  initialZoom: initialZoom,
                  showMyLocation: _locationGranted && _serviceEnabled,
                  onMapReady: (c) {
                    _mapController = c;
                    _tryCenterOnGps();
                  },
                  extraLayers: [
                    if (busPoint != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            width: 48,
                            height: 48,
                            point: busPoint,
                            child: const BusMapMarker(size: 46),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (loggedIn && routeId != null)
          PresencePromptListener(routeId: routeId),
      ],
    );
  }
}

class _LocationBanner extends StatelessWidget {
  const _LocationBanner({required this.serviceEnabled, required this.onFix});

  final bool serviceEnabled;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    return MaterialBanner(
      padding: const EdgeInsets.all(12),
      leading: const Icon(Icons.location_off, color: Colors.orange),
      content: Text(
        serviceEnabled
            ? 'Permita o acesso à localização para aparecer o seu pontinho no mapa.'
            : 'Ative a localização (GPS) do aparelho.',
      ),
      actions: [
        TextButton(onPressed: onFix, child: const Text('Abrir ajustes')),
      ],
    );
  }
}
