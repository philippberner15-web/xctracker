import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import '../models/flight.dart';
import '../services/igc_parser.dart';
import '../services/kmz_exporter.dart';

/// IGC-Import & Analyse: der eigentliche "igc2kmz"-Anwendungsfall – eine
/// bestehende Flugaufzeichnung laden, auswerten (Strecke, Höhenprofil,
/// XC-Score) und als eingefärbtes KMZ für Google Earth exportieren.
class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  Flight? _flight;
  String? _fileName;
  String? _error;
  bool _loading = false;

  Future<void> _importIgc() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['igc'],
      );
      if (result == null || result.files.single.path == null) {
        setState(() => _loading = false);
        return;
      }
      final path = result.files.single.path!;
      final content = await File(path).readAsString();
      final flight = IgcParser.parse(content);
      if (flight.points.isEmpty) {
        setState(() {
          _error = 'Keine gültigen Trackpunkte in dieser Datei gefunden.';
          _loading = false;
        });
        return;
      }
      setState(() {
        _flight = flight;
        _fileName = result.files.single.name;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'IGC-Datei konnte nicht gelesen werden: $e';
        _loading = false;
      });
    }
  }

  Future<void> _exportKmz() async {
    final flight = _flight;
    if (flight == null) return;
    final path = await KmzExporter.export(flight, name: _fileName ?? 'Flug');
    await Share.shareXFiles([XFile(path)], text: 'Flug-Analyse (KMZ)');
  }

  @override
  Widget build(BuildContext context) {
    final flight = _flight;
    return Scaffold(
      appBar: AppBar(title: const Text('IGC-Analyse')),
      body: flight == null ? _buildEmptyState() : _buildResult(flight),
      floatingActionButton: flight != null
          ? FloatingActionButton.extended(
              onPressed: _exportKmz,
              icon: const Icon(Icons.share),
              label: const Text('Als KMZ teilen'),
            )
          : null,
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.upload_file, size: 72, color: Colors.white24),
          const SizedBox(height: 16),
          const Text('Kein Flug geladen', style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Importiere eine IGC-Datei, um Strecke, Höhenprofil '
              'und XC-Score auszuwerten – und als KMZ zu exportieren.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 13),
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red)),
            ),
          ElevatedButton.icon(
            onPressed: _loading ? null : _importIgc,
            icon: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.file_open),
            label: const Text('IGC-Datei importieren'),
          ),
        ],
      ),
    );
  }

  Widget _buildResult(Flight flight) {
    final track = flight.points.map((p) => p.position).toList();
    final center = track.isEmpty ? const LatLng(47.5, 11.5) : track[track.length ~/ 2];
    final duration = flight.duration;
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60).toString().padLeft(2, '0');

    return Column(
      children: [
        SizedBox(
          height: 260,
          child: FlutterMap(
            options: MapOptions(initialCenter: center, initialZoom: 11),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.opentopomap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.xctracker.app',
              ),
              PolylineLayer(polylines: _coloredSegments(flight)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(_fileName ?? '', style: const TextStyle(color: Colors.white38)),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 2.5,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  _stat('Dauer', h > 0 ? '$h:$m h' : '$m min', Icons.timer),
                  _stat('Distanz', '${flight.totalDistanceKm.toStringAsFixed(1)} km', Icons.route),
                  _stat('Max. Höhe', '${flight.maxAltitude.round()} m', Icons.arrow_upward),
                  _stat('Höhengewinn', '${flight.gainAltitude.round()} m', Icons.trending_up),
                  _stat('Max. Steigen', '+${flight.maxVario.toStringAsFixed(1)} m/s', Icons.north),
                  _stat('Max. Sinken', '${flight.minVario.toStringAsFixed(1)} m/s', Icons.south),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.emoji_events, color: Colors.amber),
                          const SizedBox(width: 8),
                          Text('${flight.xcResult.bestScore.toStringAsFixed(2)} pt',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      Text(flight.xcResult.bestType,
                          style: const TextStyle(color: Colors.white54)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _importIgc,
                icon: const Icon(Icons.file_open),
                label: const Text('Andere Datei importieren'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Polyline> _coloredSegments(Flight flight) {
    final segments = <Polyline>[];
    final points = flight.points;
    for (var i = 1; i < points.length; i++) {
      final color = points[i].vario > 0.5
          ? Colors.green
          : points[i].vario < -1.5
              ? Colors.red
              : Colors.blue;
      segments.add(Polyline(
        points: [points[i - 1].position, points[i].position],
        color: color,
        strokeWidth: 3,
      ));
    }
    return segments;
  }

  Widget _stat(String label, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Colors.blue),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
