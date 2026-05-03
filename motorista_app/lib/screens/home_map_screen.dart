import 'dart:async';

import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/auth_providers.dart';
import '../services/driver_location_service.dart';
import '../widgets/driver_avatar_menu.dart';
import '../widgets/route_search_sheet.dart';

class HomeMapScreen extends ConsumerStatefulWidget {
  const HomeMapScreen({super.key});

  @override
  ConsumerState<HomeMapScreen> createState() => _HomeMapScreenState();
}

class _HomeMapScreenState extends ConsumerState<HomeMapScreen> {
  final _driverLocation = DriverLocationService(Supabase.instance.client);
  final _routing = RoutingService();

  List<Map<String, dynamic>> _otherBuses = [];
  List<String> _sameCityRouteIds = [];
  StreamSubscription<List<Map<String, dynamic>>>? _posSub;
  String? _boundRoute;

  bool _permissionChecked = false;
  bool _locationGranted = false;
  bool _serviceEnabled = false;

  MapController? _mapController;
  LatLng? _currentGps;
  StreamSubscription<Position>? _gpsSub;
  bool _didInitialCenter = false;

  LatLng? _destination;
  String? _destinationLabel;
  List<LatLng> _routePoints = const [];
  bool _routingLoading = false;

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
    _locationGranted = perm == LocationPermission.whileInUse ||
        perm == LocationPermission.always;
    if (mounted) setState(() => _permissionChecked = true);
    if (_locationGranted && _serviceEnabled) {
      _startGpsStream();
    }
  }

  Future<void> _startGpsStream() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        _currentGps = LatLng(last.latitude, last.longitude);
        _tryCenterOnGps();
      }
    } catch (_) {}
    await _gpsSub?.cancel();
    _gpsSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((pos) {
      _currentGps = LatLng(pos.latitude, pos.longitude);
      _tryCenterOnGps();
    });
  }

  void _tryCenterOnGps() {
    final gps = _currentGps;
    if (gps == null) return;
    if (_didInitialCenter) return;
    _mapController?.move(gps, 15);
    _didInitialCenter = true;
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _gpsSub?.cancel();
    _driverLocation.stop();
    _routing.dispose();
    super.dispose();
  }

  Future<void> _bindRealtime(String routeId) async {
    if (_boundRoute == routeId && _posSub != null) return;
    _boundRoute = routeId;

    final client = Supabase.instance.client;
    try {
      final r = await client
          .from('routes')
          .select('city_id')
          .eq('id', routeId)
          .single();
      final cityId = r['city_id'] as String;
      final routes =
          await client.from('routes').select('id').eq('city_id', cityId);
      _sameCityRouteIds =
          (routes as List).map((e) => e['id'] as String).toList();
    } catch (_) {
      _sameCityRouteIds = [routeId];
    }

    await _posSub?.cancel();
    _posSub = client
        .from('bus_positions')
        .stream(primaryKey: ['route_id', 'bus_index']).listen((rows) {
      final uid = client.auth.currentUser?.id;
      if (!mounted) return;
      setState(() {
        _otherBuses = rows.where((row) {
          final rid = row['route_id'] as String?;
          final sameCity = rid != null && _sameCityRouteIds.contains(rid);
          final otherDriver = (row['driver_id'] as String?) != uid;
          final valid = safeLatLngFromRow(row) != null;
          return sameCity && otherDriver && valid;
        }).toList();
      });
    });
    await _driverLocation.start(routeId: routeId);
  }

  Future<void> _openSearch() async {
    if (!_routing.hasKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Configure ORS_API_KEY no motorista_app/.env.'),
        ),
      );
      return;
    }
    final hit = await showRouteSearchSheet(
      context,
      service: _routing,
      near: _currentGps,
    );
    if (hit == null || !mounted) return;

    final from = _currentGps;
    if (from == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aguarde a localização atual para traçar a rota.'),
        ),
      );
      return;
    }
    setState(() {
      _destination = hit.point;
      _destinationLabel = hit.label;
      _routePoints = const [];
      _routingLoading = true;
    });
    try {
      final pts = await _routing.route(from: from, to: hit.point);
      if (!mounted) return;
      setState(() {
        _routePoints = pts;
        _routingLoading = false;
      });
      _fitRouteBounds(pts);
    } catch (e) {
      if (!mounted) return;
      setState(() => _routingLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao traçar rota: $e')),
      );
    }
  }

  void _fitRouteBounds(List<LatLng> pts) {
    final c = _mapController;
    if (c == null || pts.isEmpty) return;
    final bounds = LatLngBounds.fromPoints(pts);
    c.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(60),
      ),
    );
  }

  void _cancelRoute() {
    setState(() {
      _destination = null;
      _destinationLabel = null;
      _routePoints = const [];
    });
  }

  AstugHeader _header(String subtitle) => AstugHeader(
        subtitle: subtitle,
        initials: 'MT',
        onAvatarTap: () => showDriverAvatarMenu(context),
      );

  @override
  Widget build(BuildContext context) {
    if (!_permissionChecked) {
      return Scaffold(
        body: Column(
          children: [
            _header('Mapa'),
            const Expanded(child: Center(child: CircularProgressIndicator())),
          ],
        ),
      );
    }

    if (!_serviceEnabled || !_locationGranted) {
      return Scaffold(
        body: Column(
          children: [
            _header('Mapa'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.location_off,
                        size: 64, color: Colors.orange),
                    const SizedBox(height: 16),
                    Text(
                      !_serviceEnabled
                          ? 'Ative a localização (GPS) do aparelho para ver o mapa.'
                          : 'Permita o acesso à localização para o motorista.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      icon: const Icon(Icons.location_on),
                      label: const Text('Ativar / Permitir localização'),
                      onPressed: () async {
                        if (!_serviceEnabled) {
                          await Geolocator.openLocationSettings();
                        } else {
                          await Geolocator.openAppSettings();
                        }
                        await _ensureLocation();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final routeAsync = ref.watch(myRouteIdProvider);
    final loggedIn = Supabase.instance.client.auth.currentSession != null;

    final routeId = routeAsync.maybeWhen(
      data: (v) => v,
      orElse: () => null,
    );
    final routeLoading = routeAsync.isLoading;
    final routeErr = routeAsync.hasError ? routeAsync.error! : null;

    if (loggedIn && routeId != null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _bindRealtime(routeId));
    }

    // Estados do subtítulo (myRouteIdProvider → auth_providers.dart):
    // · sem login — sem sessão Supabase
    // · a carregar rota — FutureProvider ainda a correr
    // · erro rota — falha na query (rede, RLS, etc.); ver MaterialBanner acima
    // · sem rota — query ok mas route_id == null: não existe linha em
    //   public.route_drivers para auth.uid() (gerente ainda não vinculou este
    //   utilizador a uma rota / ônibus). Não é erro de API.
    String? status;
    if (!loggedIn) {
      status = 'sem login';
    } else if (routeLoading) {
      status = 'a carregar rota';
    } else if (routeErr != null) {
      status = 'erro rota';
    } else if (routeId == null) {
      status = 'sem rota';
    }

    final initialCenter =
        _currentGps ?? const LatLng(-14.235, -51.9253);
    final initialZoom = _currentGps != null ? 15.0 : 4.0;

    return Scaffold(
      body: Column(
        children: [
          _header(status == null ? 'Mapa' : 'Mapa · $status'),
          if (loggedIn && routeErr != null)
            MaterialBanner(
              content: Text('Não foi possível obter a rota: $routeErr'),
              actions: [
                TextButton(
                  onPressed: () => ref.invalidate(myRouteIdProvider),
                  child: const Text('Tentar outra vez'),
                ),
              ],
            ),
          if (loggedIn &&
              !routeLoading &&
              routeErr == null &&
              routeId == null)
            MaterialBanner(
              content: const Text(
                'Sem rota atribuída. O gerente deve vincular o teu utilizador '
                'a uma rota (ônibus 1 ou 2). Depois, puxa para atualizar ou '
                'reinicia a sessão.',
              ),
              actions: [
                TextButton(
                  onPressed: () => ref.invalidate(myRouteIdProvider),
                  child: const Text('Atualizar'),
                ),
              ],
            ),
          if (loggedIn && routeLoading) const LinearProgressIndicator(minHeight: 2),
          if (_destinationLabel != null)
            Container(
              color: Theme.of(context).colorScheme.secondaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.navigation_outlined),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _routingLoading
                          ? 'A traçar rota para $_destinationLabel…'
                          : 'Destino: $_destinationLabel',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: _cancelRoute,
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                AstugMap(
                  initialCenter: initialCenter,
                  initialZoom: initialZoom,
                  showMyLocation: true,
                  onMapReady: (c) {
                    _mapController = c;
                    _tryCenterOnGps();
                  },
                  extraLayers: [
                    if (_routePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: _routePoints,
                            strokeWidth: 5,
                            color: kAstugBlue,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        for (final p in _otherBuses)
                          _markerOrNull(p),
                        if (_destination != null)
                          Marker(
                            width: 40,
                            height: 40,
                            point: _destination!,
                            child: const Icon(
                              Icons.location_on,
                              color: Colors.red,
                              size: 40,
                            ),
                          ),
                      ].whereType<Marker>().toList(),
                    ),
                  ],
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_currentGps != null)
                        FloatingActionButton(
                          heroTag: 'me',
                          mini: true,
                          onPressed: () =>
                              _mapController?.move(_currentGps!, 16),
                          backgroundColor: Colors.white,
                          foregroundColor: kAstugBlue,
                          child: const Icon(Icons.my_location),
                        ),
                      const SizedBox(height: 12),
                      FloatingActionButton.extended(
                        heroTag: 'search',
                        onPressed: _openSearch,
                        backgroundColor: kAstugBlue,
                        foregroundColor: Colors.white,
                        icon: const Icon(Icons.search),
                        label: const Text('Destino'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Marker? _markerOrNull(Map<String, dynamic> row) {
    final pt = safeLatLngFromRow(row);
    if (pt == null) return null;
    return Marker(
      width: 40,
      height: 40,
      point: pt,
      child: const BusMapMarker(size: 38, bodyColor: Color(0xFFE57373)),
    );
  }
}
