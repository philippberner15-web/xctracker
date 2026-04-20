import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/flight_provider.dart';

class VarioScreen extends StatelessWidget {
  const VarioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<FlightProvider>(
      builder: (context, provider, _) {
        final vario = provider.currentVario;
        final alt = provider.currentAltBaro;
        final flight = provider.currentFlight;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Variometer'),
            actions: [
              if (provider.useExternalDevice)
                const Chip(
                  label: Text('EXTERN', style: TextStyle(fontSize: 10)),
                  backgroundColor: Colors.blue,
                ),
            ],
          ),
          body: Column(
            children: [
              // Großes Vario-Instrument
              Expanded(
                flex: 3,
                child: Center(
                  child: _VarioGauge(vario: vario),
                ),
              ),

              // Sekundäre Infos
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _BigNumber(
                        label: 'HÖHE',
                        value: '${alt.round()}',
                        unit: 'm',
                        color: Colors.cyan,
                      ),
                    ),
                    Expanded(
                      child: _BigNumber(
                        label: 'VARIO',
                        value: vario >= 0
                            ? '+${vario.toStringAsFixed(1)}'
                            : vario.toStringAsFixed(1),
                        unit: 'm/s',
                        color: vario > 0.3
                            ? Colors.green
                            : vario < -1.0
                                ? Colors.red
                                : Colors.white,
                      ),
                    ),
                    Expanded(
                      child: _BigNumber(
                        label: 'GES.',
                        value: '${((flight?.currentSpeed ?? 0) * 3.6).toStringAsFixed(0)}',
                        unit: 'km/h',
                        color: Colors.orange,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Thermik-Analyse
              if (flight != null)
                Expanded(
                  flex: 2,
                  child: _ThermikAnalysis(provider: provider),
                ),

              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
}

/// Rundes Variometer-Instrument
class _VarioGauge extends StatelessWidget {
  final double vario; // -10 bis +10 m/s
  const _VarioGauge({required this.vario});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size.width * 0.7;
    final clamped = vario.clamp(-6.0, 6.0);
    final normalized = clamped / 6.0; // -1 bis +1

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _VarioPainter(value: normalized),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                vario >= 0
                    ? '+${vario.toStringAsFixed(1)}'
                    : vario.toStringAsFixed(1),
                style: TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.bold,
                  color: vario > 0.3
                      ? Colors.green
                      : vario < -1.0
                          ? Colors.red
                          : Colors.white,
                  fontFeatures: const [FontFeature('tnum', 1)],
                ),
              ),
              const Text(
                'm/s',
                style: TextStyle(color: Colors.white54, fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VarioPainter extends CustomPainter {
  final double value; // -1 bis +1
  const _VarioPainter({required this.value});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final paint = Paint()..style = PaintingStyle.stroke;

    // Hintergrund-Ring
    paint
      ..color = Colors.white12
      ..strokeWidth = 16;
    canvas.drawCircle(center, radius, paint);

    // Wertbogen
    final sweepAngle = value * math.pi * 0.75;
    final color = value > 0 ? Colors.green : Colors.red;
    paint
      ..color = color
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi * 0.75,  // Startwinkel (unten links)
      sweepAngle,
      false,
      paint,
    );

    // Skalenstriche
    final tickPaint = Paint()
      ..color = Colors.white30
      ..strokeWidth = 1.5;
    for (int i = -6; i <= 6; i++) {
      if (i == 0) continue;
      final angle = math.pi * 0.75 + (i / 6.0) * math.pi * 0.75;
      final inner = radius - 20;
      final outer = radius + 4;
      canvas.drawLine(
        Offset(center.dx + inner * math.cos(angle), center.dy + inner * math.sin(angle)),
        Offset(center.dx + outer * math.cos(angle), center.dy + outer * math.sin(angle)),
        tickPaint,
      );
    }

    // Zeiger
    final needleAngle = math.pi * 0.75 + value * math.pi * 0.75;
    final needlePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center,
      Offset(center.dx + (radius - 25) * math.cos(needleAngle),
          center.dy + (radius - 25) * math.sin(needleAngle)),
      needlePaint,
    );
  }

  @override
  bool shouldRepaint(_VarioPainter old) => old.value != value;
}

class _BigNumber extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;

  const _BigNumber({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 26, fontWeight: FontWeight.bold)),
          Text(unit, style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      ),
    );
  }
}

class _ThermikAnalysis extends StatelessWidget {
  final FlightProvider provider;
  const _ThermikAnalysis({required this.provider});

  @override
  Widget build(BuildContext context) {
    final flight = provider.currentFlight;
    if (flight == null) return const SizedBox.shrink();

    // Letzte 30 Sekunden analysieren
    final now = DateTime.now();
    final recentPoints = flight.points
        .where((p) => now.difference(p.time).inSeconds <= 30)
        .toList();

    double avgVario = 0;
    double maxRecentVario = 0;
    if (recentPoints.isNotEmpty) {
      avgVario = recentPoints.map((p) => p.vario).reduce((a, b) => a + b) /
          recentPoints.length;
      maxRecentVario = recentPoints.map((p) => p.vario).reduce(math.max);
    }

    final isInThermal = avgVario > 0.5;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isInThermal
            ? Colors.green.shade900.withOpacity(0.3)
            : const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isInThermal ? Colors.green : Colors.white12,
          width: isInThermal ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isInThermal ? Icons.thermostat : Icons.air,
                color: isInThermal ? Colors.green : Colors.white38,
              ),
              const SizedBox(width: 8),
              Text(
                isInThermal ? 'THERMIK ERKANNT' : 'Thermik-Assistent',
                style: TextStyle(
                  color: isInThermal ? Colors.green : Colors.white54,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _thermalStat('Ø Steigen (30s)',
                  '${avgVario >= 0 ? '+' : ''}${avgVario.toStringAsFixed(1)} m/s'),
              _thermalStat('Peak',
                  '+${maxRecentVario.toStringAsFixed(1)} m/s'),
              _thermalStat('Max. Flug',
                  '+${flight.maxVario.toStringAsFixed(1)} m/s'),
            ],
          ),
          if (isInThermal) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (avgVario / 5.0).clamp(0.0, 1.0),
              backgroundColor: Colors.green.shade900,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.green.shade300),
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ],
      ),
    );
  }

  Widget _thermalStat(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
      ],
    );
  }
}

