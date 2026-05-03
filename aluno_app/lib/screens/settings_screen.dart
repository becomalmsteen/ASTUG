import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:location_picker_flutter_map/location_picker_flutter_map.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/avatar_menu.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _school = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  double? _lat;
  double? _lng;
  bool _loading = true;
  bool _previewMode = false;
  int? _daysPerWeek; // null = não definido, 7 = todos
  final Set<int> _weekdays = {}; // 1..7 (Seg..Dom)

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _previewMode = true;
        });
      }
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();
      if (row != null) {
        _school.text = row['school_name'] as String? ?? '';
        _phone.text = row['phone'] as String? ?? '';
        _address.text = row['address_text'] as String? ?? '';
        _lat = (row['address_lat'] as num?)?.toDouble();
        _lng = (row['address_lng'] as num?)?.toDouble();
        _daysPerWeek = (row['bus_days_per_week'] as num?)?.toInt();
        final rawDays = row['bus_weekdays'];
        if (rawDays is List) {
          _weekdays
            ..clear()
            ..addAll(rawDays.whereType<num>().map((n) => n.toInt()));
        }
      }
    } catch (_) {
      /* ignore */
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Faça login para guardar as alterações.'),
        ),
      );
      return;
    }
    try {
      await Supabase.instance.client.from('profiles').update({
        'school_name': _school.text.trim(),
        'phone': _phone.text.trim(),
        'address_text': _address.text.trim(),
        'address_lat': _lat,
        'address_lng': _lng,
        'bus_days_per_week': _daysPerWeek,
        'bus_weekdays': _weekdays.toList()..sort(),
      }).eq('id', uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perfil guardado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Future<void> _pickOnMap() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('Escolher endereço')),
          body: FlutterLocationPicker(
            initZoom: 16,
            minZoomLevel: 5,
            maxZoomLevel: 18,
            trackMyPosition: true,
            mapLanguage: 'pt',
            userAgent: 'ASTUG-Aluno/1.0',
            onPicked: (picked) {
              setState(() {
                _lat = picked.latLong.latitude;
                _lng = picked.latLong.longitude;
                final a = picked.address;
                if (a.isNotEmpty) _address.text = a;
              });
              Navigator.pop(ctx);
            },
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _school.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  AstugHeader _header() => AstugHeader(
        subtitle: 'Configurações',
        initials: 'AL',
        onAvatarTap: () => showStudentAvatarMenu(context),
      );

  String _wdLabel(int v) {
    switch (v) {
      case 1:
        return 'Seg';
      case 2:
        return 'Ter';
      case 3:
        return 'Qua';
      case 4:
        return 'Qui';
      case 5:
        return 'Sex';
      case 6:
        return 'Sáb';
      case 7:
        return 'Dom';
      default:
        return '$v';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: Column(
          children: [
            _header(),
            const Expanded(child: Center(child: CircularProgressIndicator())),
          ],
        ),
      );
    }
    return Scaffold(
      body: Column(
        children: [
          _header(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_previewMode)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Pré-visualização (sem login). Os campos não são salvos '
                      'enquanto não entrar com a sua conta.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                TextField(
                  controller: _school,
                  decoration: const InputDecoration(
                    labelText: 'Nome da escola',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Telefone',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _address,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Endereço residencial',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _daysPerWeek,
                  decoration: const InputDecoration(
                    labelText: 'Dias por semana que usa o ônibus',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('— não definido —')),
                    DropdownMenuItem(value: 7, child: Text('Todos (7)')),
                    DropdownMenuItem(value: 5, child: Text('5 dias')),
                    DropdownMenuItem(value: 3, child: Text('3 dias')),
                    DropdownMenuItem(value: 1, child: Text('1 dia')),
                  ],
                  onChanged: (v) => setState(() => _daysPerWeek = v),
                ),
                const SizedBox(height: 12),
                Text(
                  'Quais dias?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in const [1, 2, 3, 4, 5, 6, 7])
                      FilterChip(
                        label: Text(_wdLabel(d)),
                        selected: _weekdays.contains(d),
                        onSelected: (on) => setState(() {
                          if (on) {
                            _weekdays.add(d);
                          } else {
                            _weekdays.remove(d);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickOnMap,
                  icon: const Icon(Icons.map),
                  label: const Text('Escolher no mapa'),
                ),
                if (_lat != null && _lng != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Lat: $_lat  Lng: $_lng'),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _save,
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
