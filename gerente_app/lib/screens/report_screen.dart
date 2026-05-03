import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/auth_providers.dart';
import '../providers/manager_data.dart';
import '../widgets/astug_header.dart';

const _kAll = '__all__';

class _AggregatedRow {
  _AggregatedRow({
    required this.studentName,
    required this.studentEmail,
    required this.routeName,
    required this.itinerarioName,
    required this.school,
  });

  final String studentName;
  final String studentEmail;
  final String routeName;
  final String itinerarioName;
  final String school;
  int yesCount = 0;
  int noCount = 0;
  int sessions = 0;
}

class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key});

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  // Por enquanto: permite teste por 1 dia.
  // Depois podemos expandir para semana, 3m, 6m, anual.
  bool _byDay = true;
  DateTime _day = DateTime.now();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month - 1, 1);
  String? _itinerarioId;
  String? _routeId;
  bool _loading = false;
  List<_AggregatedRow> _rows = [];
  List<Map<String, dynamic>> _detail = [];

  String _monthLabel(DateTime d) => DateFormat('MMMM/yyyy', 'pt_BR').format(d);
  String _dayLabel(DateTime d) => DateFormat('dd/MM/yyyy', 'pt_BR').format(d);

  DateTime get _monthStart => DateTime(_month.year, _month.month, 1);
  DateTime get _monthEnd => DateTime(_month.year, _month.month + 1, 1);
  DateTime get _dayStart => DateTime(_day.year, _day.month, _day.day);
  DateTime get _dayEnd => DateTime(_day.year, _day.month, _day.day + 1);

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Escolha um mês (o dia é ignorado)',
    );
    if (picked == null) return;
    setState(() => _month = DateTime(picked.year, picked.month, 1));
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 2, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Escolha um dia',
    );
    if (picked == null) return;
    setState(() => _day = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _rows = const [];
      _detail = const [];
    });
    try {
      final client = ref.read(supabaseClientProvider);
      // Garantir intervalo em UTC: `session_started_at` é timestamptz.
      final start = (_byDay ? _dayStart : _monthStart).toUtc();
      final end = (_byDay ? _dayEnd : _monthEnd).toUtc();
      final res = await client.functions.invoke(
        'admin-presence-export',
        body: {
          'start': start.toIso8601String(),
          'end': end.toIso8601String(),
          'route_id': _routeId,
        },
      );
      if (res.status != 200) {
        throw Exception(res.data ?? 'status=${res.status}');
      }
      final data = res.data;
      final raw = (data is Map && data['rows'] is List) ? (data['rows'] as List) : const [];
      final rawList = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();

      // Filtra por itinerário em memória (vista exporta itinerario_id / itinerario_nome).
      final byStudent = <String, _AggregatedRow>{};
      final keptDetail = <Map<String, dynamic>>[];
      for (final map in rawList) {
        if (_itinerarioId != null &&
            map['itinerario_id'] != _itinerarioId) {
          continue;
        }
        keptDetail.add(map);
        final key = map['student_id'] as String;
        final agg = byStudent.putIfAbsent(
          key,
          () => _AggregatedRow(
            studentName: (map['student_name'] as String?) ??
                (map['student_email'] as String? ?? '—'),
            studentEmail: (map['student_email'] as String?) ?? '',
            routeName: (map['route_name'] as String?) ?? '—',
            itinerarioName: (map['itinerario_nome'] as String?) ??
                (map['city_name'] as String?) ??
                '—',
            school: (map['school_name'] as String?) ?? '',
          ),
        );
        agg.sessions++;
        if (map['answer'] == true) {
          agg.yesCount++;
        } else {
          agg.noCount++;
        }
      }

      if (mounted) {
        setState(() {
          _rows = byStudent.values.toList()
            ..sort((a, b) => a.studentName.compareTo(b.studentName));
          _detail = keptDetail;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download() async {
    if (_rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gere o relatório primeiro.')),
      );
      return;
    }
    try {
      final excel = Excel.createExcel();
      excel.rename('Sheet1', 'Relatório');
      final sheet = excel['Relatório'];
      sheet.appendRow([
        TextCellValue('Aluno'),
        TextCellValue('E-mail'),
        TextCellValue('Escola'),
        TextCellValue('Itinerário'),
        TextCellValue('Rota'),
        TextCellValue('Viajou (sim)'),
        TextCellValue('Não viajou (não)'),
        TextCellValue('Total sessões'),
      ]);
      for (final r in _rows) {
        sheet.appendRow([
          TextCellValue(r.studentName),
          TextCellValue(r.studentEmail),
          TextCellValue(r.school),
          TextCellValue(r.itinerarioName),
          TextCellValue(r.routeName),
          IntCellValue(r.yesCount),
          IntCellValue(r.noCount),
          IntCellValue(r.sessions),
        ]);
      }

      // Aba detalhada: 1 linha por sessão/resposta (com data/horário).
      excel['Detalhado'];
      final det = excel['Detalhado'];
      det.appendRow([
        TextCellValue('Data/hora sessão'),
        TextCellValue('Aluno'),
        TextCellValue('E-mail'),
        TextCellValue('Rota'),
        TextCellValue('Itinerário'),
        TextCellValue('Resposta'),
      ]);
      for (final m in _detail) {
        final when = (m['session_started_at'] as String?) ?? '';
        final student = (m['student_name'] as String?) ??
            (m['student_email'] as String? ?? '—');
        final email = (m['student_email'] as String?) ?? '';
        final route = (m['route_name'] as String?) ?? '—';
        final itinerario = (m['itinerario_nome'] as String?) ??
            (m['city_name'] as String?) ??
            '—';
        final ans = m['answer'] == true ? 'SIM' : 'NÃO';
        det.appendRow([
          TextCellValue(when),
          TextCellValue(student),
          TextCellValue(email),
          TextCellValue(route),
          TextCellValue(itinerario),
          TextCellValue(ans),
        ]);
      }
      final bytes = excel.encode();
      if (bytes == null) {
        throw StateError('Falha a codificar XLSX.');
      }
      final dir = await getTemporaryDirectory();
      final fileName =
          _byDay
              ? 'astug_relatorio_${DateFormat('yyyy_MM_dd').format(_day)}.xlsx'
              : 'astug_relatorio_${DateFormat('yyyy_MM').format(_month)}.xlsx';
      final path = '${dir.path}${Platform.pathSeparator}$fileName';
      final file = File(path);
      await file.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          text: 'Relatório ASTUG ${_monthLabel(_month)}',
          files: [XFile(path)],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao gerar Excel: $e')),
        );
      }
    }
  }

  AstugHeader _header() => AstugHeader(
        subtitle: 'Relatório mensal',
        onAvatarTap: () => showAstugAvatarPlaceholder(context),
      );

  String _routeDropdownLabel(Map<String, dynamic> r) {
    final it = r['itinerarios'];
    final nome = it is Map ? it['nome'] as String? : null;
    final n = r['name'] as String? ?? '—';
    return '$n · ${nome ?? '—'}';
  }

  @override
  Widget build(BuildContext context) {
    final itinerariosAsync = ref.watch(itinerariosListProvider);
    final routesAsync = ref.watch(routesListProvider);

    return Scaffold(
      body: Column(
        children: [
          _header(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _byDay ? _pickDay : _pickMonth,
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          _byDay
                              ? 'Dia: ${_dayLabel(_day)}'
                              : 'Mês: ${_monthLabel(_month)}',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Dia')),
                    ButtonSegment(value: false, label: Text('Mês')),
                  ],
                  selected: {_byDay},
                  onSelectionChanged: (v) => setState(() => _byDay = v.first),
                ),
                const SizedBox(height: 8),
                itinerariosAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Erro itinerários: $e'),
                  data: (itins) => DropdownButtonFormField<String>(
                    value: _itinerarioId ?? _kAll,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Itinerário',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: _kAll,
                        child: Text('Todos'),
                      ),
                      for (final it in itins)
                        DropdownMenuItem<String>(
                          value: it['id'] as String,
                          child: Text(it['nome'] as String? ?? ''),
                        ),
                    ],
                    onChanged: (v) => setState(
                      () {
                        _itinerarioId =
                            (v == null || v == _kAll) ? null : v;
                        _routeId = null;
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                routesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Erro rotas: $e'),
                  data: (routes) {
                    final filtered = _itinerarioId == null
                        ? routes
                        : routes
                            .where((r) => r['itinerario_id'] == _itinerarioId)
                            .toList();
                    final value = filtered.any((r) => r['id'] == _routeId)
                        ? _routeId!
                        : _kAll;
                    return DropdownButtonFormField<String>(
                      value: value,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Rota',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: _kAll,
                          child: Text('Todas'),
                        ),
                        for (final r in filtered)
                          DropdownMenuItem<String>(
                            value: r['id'] as String,
                            child: Text(
                              _routeDropdownLabel(r),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(
                        () => _routeId =
                            (v == null || v == _kAll) ? null : v,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _generate,
                        icon: _loading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.bar_chart),
                        label: const Text('Gerar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _rows.isEmpty ? null : _download,
                        icon: const Icon(Icons.download),
                        label: const Text('Baixar .xlsx'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _rows.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Escolha o mês e toque em "Gerar".',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: MediaQuery.of(context).size.width,
                      ),
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Aluno')),
                          DataColumn(label: Text('Escola')),
                          DataColumn(label: Text('Itinerário')),
                          DataColumn(label: Text('Rota')),
                          DataColumn(label: Text('Sim'), numeric: true),
                          DataColumn(label: Text('Não'), numeric: true),
                          DataColumn(label: Text('Sessões'), numeric: true),
                        ],
                        rows: [
                          for (final r in _rows)
                            DataRow(
                              cells: [
                                DataCell(Text(r.studentName)),
                                DataCell(Text(r.school)),
                                DataCell(Text(r.itinerarioName)),
                                DataCell(Text(r.routeName)),
                                DataCell(Text('${r.yesCount}')),
                                DataCell(Text('${r.noCount}')),
                                DataCell(Text('${r.sessions}')),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
