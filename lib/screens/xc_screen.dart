import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../services/flight_provider.dart';
import '../models/flight.dart';
import '../models/xc_result.dart';

class XcScreen extends StatelessWidget {
  const XcScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<FlightProvider>(
      builder: (context, provider, _) {
        final flight = provider.currentFlight;
        final xc = flight?.xcResult ?? XcResult.empty;

        return Scaffold(
          appBar: AppBar(
            title: const Text('XC Score'),
          ),
          body: flight == null
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.emoji_events_outlined, size: 72, color: Colors.white24),
                      SizedBox(height: 16),
                      Text('Kein aktiver Flug', style: TextStyle(color: Colors.white54)),
                    ],
                  ),
                )
              : Column(
                  children: [
                    // Score-Banner
                    _ScoreBanner(xc: xc),

                    // Dreieck-Karte
                    if (xc.trianglePoints.length >= 3)
                      SizedBox(
                        height: 220,
                        child: _TriangleMap(flight: flight, xc: xc),
                      ),

                    // Detaillierte Scores
                    Expanded(
                      child: _XcDetails(xc: xc),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _ScoreBanner extends StatelessWidget {
  final XcResult xc;
  const _ScoreBanner({required this.xc});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: xc.faiValid
              ? [Colors.green.shade900, Colors.green.shade700]
              : [const Color(0xFF1A2333), const Color(0xFF243045)],
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.emoji_events,
                  color: xc.faiValid ? Colors.amber : Colors.white54, size: 28),
              const SizedBox(width: 8),
              Text(
                '${xc.bestScore.toStringAsFixed(2)} pt',
                style: const TextStyle(
                    fontSize: 42, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              xc.bestType,
              style: const TextStyle(color: Colors.white70, letterSpacing: 1),
            ),
          ),
          if (xc.faiValid)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('✓ FAI-Dreieck gültig',
                  style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

class _TriangleMap extends StatelessWidget {
  final Flight flight;
  final XcResult xc;
  const _TriangleMap({required this.flight, required this.xc});

  @override
  Widget build(BuildContext context) {
    final allPoints = [
      ...flight.points.map((p) => p.position),
      ...xc.trianglePoints,
    ];

    // Bounds berechnen
    final lats = allPoints.map((p) => p.latitude).toList();
    final lons = allPoints.map((p) => p.longitude).toList();
    final center = LatLng(
      (lats.reduce((a, b) => a + b)) / lats.length,
      (lons.reduce((a, b) => a + b)) / lons.length,
    );

    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: 11,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.opentopomap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.xctracker.app',
        ),
        // Track
        PolylineLayer(
          polylines: [
            Polyline(
              points: flight.points.map((p) => p.position).toList(),
              color: Colors.blue.withOpacity(0.6),
              strokeWidth: 2,
            ),
          ],
        ),
        // Dreieck
        PolygonLayer(
          polygons: [
            Polygon(
              points: [
                ...xc.trianglePoints,
                xc.trianglePoints.first,
              ],
              color: (xc.faiValid ? Colors.green : Colors.orange).withOpacity(0.2),
              borderColor: xc.faiValid ? Colors.green : Colors.orange,
              borderStrokeWidth: 2.5,
            ),
          ],
        ),
        // Dreieck-Punkte
        MarkerLayer(
          markers: xc.trianglePoints.asMap().entries.map((e) {
            return Marker(
              point: e.value,
              width: 30,
              height: 30,
              child: CircleAvatar(
                radius: 12,
                backgroundColor:
                    xc.faiValid ? Colors.green : Colors.orange,
                child: Text('${e.key + 1}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold)),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _XcDetails extends StatelessWidget {
  final XcResult xc;
  const _XcDetails({required this.xc});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Scoring-Typen
          _ScoreRow(
            label: 'Freie Distanz',
            distance: xc.freeDistance,
            score: xc.freeDistance * 1.0,
            factor: 1.0,
            icon: Icons.straighten,
            isBest: xc.bestType == 'Freie Distanz',
          ),
          const SizedBox(height: 8),
          _ScoreRow(
            label: 'Strecke & Rückkehr',
            distance: xc.outAndReturn,
            score: xc.outAndReturn * 1.2,
            factor: 1.2,
            icon: Icons.swap_horiz,
            isBest: xc.bestType == 'Strecke & Rückkehr',
          ),
          const SizedBox(height: 8),
          _ScoreRow(
            label: 'Flaches Dreieck',
            distance: xc.flatTriangle,
            score: xc.flatTriangle * 1.2,
            factor: 1.2,
            icon: Icons.change_history,
            isBest: xc.bestType == 'Flaches Dreieck',
          ),
          const SizedBox(height: 8),
          _ScoreRow(
            label: 'FAI-Dreieck',
            distance: xc.faiTriangle,
            score: xc.faiTriangle * 1.4,
            factor: 1.4,
            icon: Icons.star,
            isBest: xc.bestType == 'FAI-Dreieck',
            isValid: xc.faiValid,
            highlight: Colors.green,
          ),

          // FAI-Erklärung
          if (!xc.faiValid && xc.flatTriangle > 0)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade900.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade800),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'FAI-Dreieck ungültig: Kürzester Schenkel muss ≥28% '
                        'des Gesamtumfangs sein.',
                        style: TextStyle(color: Colors.orange, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  final String label;
  final double distance;
  final double score;
  final double factor;
  final IconData icon;
  final bool isBest;
  final bool isValid;
  final Color? highlight;

  const _ScoreRow({
    required this.label,
    required this.distance,
    required this.score,
    required this.factor,
    required this.icon,
    this.isBest = false,
    this.isValid = true,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    final color = !isValid
        ? Colors.white24
        : isBest
            ? (highlight ?? Colors.blue)
            : Colors.white60;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isBest
            ? (highlight ?? Colors.blue).withOpacity(0.1)
            : const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isBest ? (highlight ?? Colors.blue) : Colors.white12,
          width: isBest ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        color: color,
                        fontWeight:
                            isBest ? FontWeight.bold : FontWeight.normal,
                        fontSize: 14)),
                Text(
                  '${distance.toStringAsFixed(1)} km × $factor',
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${score.toStringAsFixed(2)} pt',
                style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.bold),
              ),
              if (isBest)
                const Text('BEST',
                    style: TextStyle(
                        color: Colors.amber,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1)),
            ],
          ),
        ],
      ),
    );
  }
}
