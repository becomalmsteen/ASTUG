import 'dart:async';

import 'package:astug_core/astug_core.dart';
import 'package:flutter/material.dart';

/// Mostra tempos estimados: ônibus → paragem do aluno; paragem → escola.
class StudentEtaBanner extends StatefulWidget {
  const StudentEtaBanner({
    super.key,
    required this.busPoint,
    required this.stopPoint,
    required this.schoolPoint,
  });

  final LatLng? busPoint;
  final LatLng? stopPoint;
  final LatLng? schoolPoint;

  @override
  State<StudentEtaBanner> createState() => _StudentEtaBannerState();
}

class _StudentEtaBannerState extends State<StudentEtaBanner> {
  final _routing = RoutingService();
  Timer? _debounce;

  String? _toStopText;
  String? _toSchoolText;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant StudentEtaBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busPoint != widget.busPoint ||
        oldWidget.stopPoint != widget.stopPoint ||
        oldWidget.schoolPoint != widget.schoolPoint) {
      _schedule();
    }
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 650), _compute);
  }

  Future<void> _compute() async {
    if (!mounted) return;
    final bus = widget.busPoint;
    final stop = widget.stopPoint;
    final school = widget.schoolPoint;

    if (bus == null || stop == null) {
      setState(() {
        _toStopText = null;
        _toSchoolText = null;
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);

    Duration? toStop;
    Duration? toSchool;

    try {
      if (_routing.hasKey) {
        final r1 = await _routing.routeWithMetrics(from: bus, to: stop);
        if (r1.durationSeconds > 0) {
          toStop = Duration(seconds: r1.durationSeconds);
        }
        if (school != null) {
          final r2 = await _routing.routeWithMetrics(from: stop, to: school);
          if (r2.durationSeconds > 0) {
            toSchool = Duration(seconds: r2.durationSeconds);
          }
        }
      }
    } catch (_) {
      /* fallback abaixo */
    }

    toStop ??= etaStraightLineApprox(from: bus, to: stop);
    if (school != null) {
      toSchool ??= etaStraightLineApprox(from: stop, to: school);
    }

    if (!mounted) return;
    final approx = !_routing.hasKey;
    setState(() {
      _loading = false;
      _toStopText =
          '${approx ? '≈ ' : ''}Ônibus até à tua paragem: ${_fmt(toStop!)}';
      _toSchoolText = school == null || toSchool == null
          ? null
          : '${approx ? '≈ ' : ''}Da paragem à escola: ${_fmt(toSchool)}';
    });
  }

  static String _fmt(Duration d) {
    if (d.inMinutes >= 60) {
      return '${d.inHours} h ${d.inMinutes.remainder(60)} min';
    }
    if (d.inMinutes < 1) {
      return '< 1 min';
    }
    return '${d.inMinutes} min';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _routing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_toStopText == null && _toSchoolText == null && !_loading) {
      return const SizedBox.shrink();
    }
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_loading)
              const LinearProgressIndicator(minHeight: 2)
            else ...[
              if (_toStopText != null)
                Text(_toStopText!, style: Theme.of(context).textTheme.bodySmall),
              if (_toSchoolText != null)
                Text(_toSchoolText!,
                    style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
