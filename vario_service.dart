import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../services/flight_provider.dart';
import '../models/airspace.dart';
import '../models/flight.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  bool _followMode = true;
  bool _showAirspace = true;
  int _mapStyle = 0; // 0=OpenTopoMap, 1=OSM, 2=Satellite

  static const _mapStyles = [
    'https://tile.opentopomap.org/{z}/{x}/{y}.png',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
  ];
  static const _mapStyleNames = ['Topo', 'OSM', 'Satellit'];

  @override
  Widget build(BuildContext context) {
    return Consumer<FlightProvider>(
      builder: (context, provider, _) {
        final flight = provider.currentFlight;
        final track = flight?.points.map((p) => p.position).toList() ?? [];
        final currentPos = flight?.currentPosition;

        // Auto-Follow
        if (_followMode && currentPos != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            try {
              _mapController.move(currentPos, _mapController.camera.zoom);
            } catch (_) {}
          });
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Karte'),
            actions: [
              // Karten-Stil wechseln
              TextButton(
                onPressed: () => setState(() => _mapStyle = (_mapStyle + 1) % 3),
                child: Text(_mapStyleNames[_mapStyle],
                    style: const TextStyle(color: Colors.white70)),
              ),
              // Luftraum-Toggle
              IconButton(
                icon: Icon(_showAirspace
                    ? Icons.layers
                    : Icons.layers_clear,
                    color: _showAirspace ? Colors.blue : Colors.grey),
                tooltip: 'Lufträume',
                onPressed: () => setState(() => _showAirspace = !_showAirspace),
              ),
              // Follow-Mode
              IconButton(
                icon: Icon(_followMode
                    ? Icons.gps_fixed
                    : Icons.gps_not_fixed,
                    color: _followMode ? Colors.blue : Colors.grey),
                tooltip: 'GPS-Tracking',
                onPressed: () => setState(() => _followMode = !_followMode),
              ),
            ],
          ),
          body: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: currentPos ?? const LatLng(47.5, 11.5),
                  initialZoom: 13,
                  onTap: (_, __) => setState(() => _followMode = false),
                  maxZoom: 18,
                  minZoom: 3,
                ),
                children: [
                  // Basiskarte
                  TileLayer(
                    urlTemplate: _mapStyles[_mapStyle],
                    userAgentPackageName: 'com.xctracker.app',
                  ),

                  // Lufträume
                  if (_showAirspace)
                    PolygonLayer(
                      polygons: provider.airspaceService.airspaces
                          .map((a) => _buildAirspacePolygon(a))
                          .toList(),
                    ),

                  // Flugtrack
                  if (track.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: track,
                          strokeWidth: 3.0,
                          color: _trackColor(provider),
                        ),
                      ],
                    ),

                  // XC-Dreieck
                  if (flight?.xcResult.trianglePoints.isNotEmpty == true)
                    PolygonLayer(
                      polygons: [
                        Polygon(
                          points: [
                            ...flight!.xcResult.trianglePoints,
                            flight.xcResult.trianglePoints.first,
                          ],
                          color: Colors.green.withOpacity(0.15),
                          borderColor: flight.xcResult.faiValid
                              ? Colors.green
                              : Colors.orange,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),

                  // Aktuelle Position
                  if (currentPos != null)
                    MarkerLayer(
                      markers: [
                        _buildPositionMarker(currentPos, flight),
                        if (flight?.launchPoint != null)
                          _buildLaunchMarker(flight!.launchPoint!),
                      ],
                    ),
                ],
              ),

              // Info-Overlay (Höhe, Vario, Speed)
              Positioned(
                top: 12,
                left: 12,
                child: _InfoCard(provider: provider, flight: flight),
              ),

              // Luftraum-Warnung
              if (provider.airspaceWarnings.isNotEmpty)
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: _AirspaceWarningCard(
                      warnings: provider.airspaceWarnings),
                ),
            ],
          ),
        );
      },
    );
  }

  Color _trackColor(FlightProvider provider) {
    final vario = provider.currentVario;
    if (vario > 1.0) return Colors.green;
    if (vario < -1.5) return Colors.red;
    return Colors.blue;
  }

  Polygon _buildAirspacePolygon(Airspace airspace) {
    final colorHex = Airspace.classColors[airspace.airClass] ?? 0xFF888888;
    final color = Color(colorHex);
    return Polygon(
      points: airspace.polygon,
      color: color.withOpacity(0.12),
      borderColor: color.withOpacity(0.7),
      borderStrokeWidth: 1.5,
      label: '${airspace.name}\n${airspace.floor} – ${airspace.ceiling}',
      labelStyle: const TextStyle(color: Colors.white, fontSize: 10),
    );
  }

  Marker _buildPositionMarker(LatLng pos, Flight? flight) {
    return Marker(
      point: pos,
      width: 50,
      height: 50,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.blue.withOpacity(0.2),
              border: Border.all(color: Colors.blue, width: 1),
            ),
          ),
          const Icon(Icons.navigation, color: Colors.blue, size: 28),
        ],
      ),
    );
  }

  Marker _buildLaunchMarker(LatLng pos) {
    return Marker(
      point: pos,
      width: 30,
      height: 30,
      child: const Icon(Icons.flag, color: Colors.green, size: 28),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final FlightProvider provider;
  final Flight? flight;

  const _InfoCard({required this.provider, required this.flight});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.75),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(Icons.height, 'ALT', '${provider.currentAltBaro.round()} m'),
          const SizedBox(height: 4),
          _row(Icons.arrow_upward,
              provider.currentVario >= 0 ? 'STEIG' : 'SINK',
              '${provider.currentVario >= 0 ? '+' : ''}${provider.currentVario.toStringAsFixed(1)} m/s',
              color: provider.currentVario > 0 ? Colors.green : Colors.red),
          const SizedBox(height: 4),
          _row(Icons.speed, 'GND',
              '${((flight?.currentSpeed ?? 0) * 3.6).toStringAsFixed(0)} km/h'),
          if (flight != null) ...[
            const SizedBox(height: 4),
            _row(Icons.route, 'XC',
                '${flight!.xcResult.bestScore.toStringAsFixed(1)} pt'),
          ],
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value, {Color? color}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color ?? Colors.white60),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(color: Colors.white60, fontSize: 11)),
        const SizedBox(width: 6),
        Text(value,
            style: TextStyle(
                color: color ?? Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _AirspaceWarningCard extends StatelessWidget {
  final List<dynamic> warnings;
  const _AirspaceWarningCard({required this.warnings});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade900.withOpacity(0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red, width: 1.5),
      ),
      child: Column(
        children: warnings
            .map((w) => Text(
                  w.description,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ))
            .toList(),
      ),
    );
  }
}

