import 'dart:async';

import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';

/// Abre um bottom sheet com busca de endereço (lupa). Devolve o [GeocodeHit]
/// escolhido, ou `null` se cancelar.
Future<GeocodeHit?> showRouteSearchSheet(
  BuildContext context, {
  required RoutingService service,
  LatLng? near,
}) {
  return showModalBottomSheet<GeocodeHit>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _RouteSearchSheet(service: service, near: near),
  );
}

class _RouteSearchSheet extends StatefulWidget {
  const _RouteSearchSheet({required this.service, this.near});

  final RoutingService service;
  final LatLng? near;

  @override
  State<_RouteSearchSheet> createState() => _RouteSearchSheetState();
}

class _RouteSearchSheetState extends State<_RouteSearchSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<GeocodeHit> _hits = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    if (q.trim().length < 3) {
      if (mounted) {
        setState(() {
          _hits = const [];
          _error = null;
          _loading = false;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.service.search(q, near: widget.near);
      if (!mounted) return;
      setState(() {
        _hits = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          constraints: BoxConstraints(maxHeight: mq.size.height * 0.8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    'Para onde vai?',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ctrl,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onChanged,
                onSubmitted: _search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Digite o endereço ou bairro',
                  border: const OutlineInputBorder(),
                  suffixIcon: _ctrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _ctrl.clear();
                            setState(() => _hits = const []);
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Erro: $_error',
                    style: const TextStyle(color: Colors.red),
                  ),
                )
              else if (_hits.isEmpty && _ctrl.text.trim().length >= 3)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Nenhum resultado.'),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _hits.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final h = _hits[i];
                      return ListTile(
                        leading: const Icon(Icons.place_outlined),
                        title: Text(h.label),
                        subtitle: h.region != null
                            ? Text('${h.region}${h.country != null ? ' · ${h.country}' : ''}')
                            : null,
                        onTap: () => Navigator.of(context).pop(h),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
