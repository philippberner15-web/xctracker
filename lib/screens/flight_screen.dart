import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/flight_provider.dart';
import '../models/flight.dart';

class FlightScreen extends StatelessWidget {
  const FlightScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<FlightProvider>(
      builder: (context, provider, _) {
        final flight = provider.currentFlight;
        final status = provider.status;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Flug'),
            actions: [
              if (status == FlightStatus.recording || status == FlightStatus.paused)
                IconButton(
                  icon: Icon(status == FlightStatus.recording
                      ? Icons.pause
                      : Icons.play_arrow),
                  tooltip: status == FlightStatus.recording ? 'Pause' : 'Weiter',
                  onPressed: provider.togglePause,
                ),
            ],
          ),
          body: Column(
            children: [
              // Statusanzeige
              _StatusBanner(status: status),

              // Statistiken
              if (flight != null)
                Expanded(
                  child: _FlightStats(flight: flight, provider: provider),
                )
              else
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.paragliding, size: 72, color: Colors.white24),
                        SizedBox(height: 16),
                        Text('Kein aktiver Flug',
                            style: TextStyle(color: Colors.white54, fontSize: 18)),
                        SizedBox(height: 8),
                        Text('Drücke Starten um aufzuzeichnen',
                            style: TextStyle(color: Colors.white38)),
                      ],
                    ),
                  ),
                ),

              // Start/Stop-Button
              Padding(
                padding: const EdgeInsets.all(24),
                child: _FlightButton(provider: provider),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final FlightStatus status;
  const _StatusBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    String text;
    IconData icon;

    switch (status) {
      case FlightStatus.recording:
        color = Colors.green;
        text = '● AUFNAHME';
        icon = Icons.fiber_manual_record;
        break;
      case FlightStatus.paused:
        color = Colors.orange;
        text = '⏸ PAUSE';
        icon = Icons.pause_circle;
        break;
      case FlightStatus.finished:
        color = Colors.blue;
        text = '✓ BEENDET';
        icon = Icons.check_circle;
        break;
      default:
        color = Colors.grey;
        text = 'BEREIT';
        icon = Icons.radio_button_unchecked;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: color.withOpacity(0.15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Text(text,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2)),
        ],
      ),
    );
  }
}

class _FlightStats extends StatelessWidget {
  final Flight flight;
  final FlightProvider provider;
  const _FlightStats({required this.flight, required this.provider});

  @override
  Widget build(BuildContext context) {
    final duration = flight.duration;
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final durationStr = h > 0 ? '$h:$m:$s' : '$m:$s';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Zeit & Distanz
          _StatGrid(items: [
            _StatItem('Zeit', durationStr, Icons.timer),
            _StatItem('Distanz', '${flight.totalDistanceKm.toStringAsFixed(1)} km', Icons.route),
            _StatItem('Punkte', '${flight.points.length}', Icons.location_on),
            _StatItem('Start', DateFormat('HH:mm').format(flight.startTime), Icons.play_arrow),
          ]),
          const SizedBox(height: 16),

          // Höhen
          _SectionCard(
            title: 'Höhe',
            icon: Icons.height,
            items: [
              _StatItem('Aktuell', '${provider.currentAltBaro.round()} m', Icons.my_location),
              _StatItem('Maximum', '${flight.maxAltitude.round()} m', Icons.arrow_upward),
              _StatItem('Minimum', flight.minAltitude == double.infinity
                  ? '– m' : '${flight.minAltitude.round()} m', Icons.arrow_downward),
              _StatItem('Gewinn', '${flight.gainAltitude.round()} m', Icons.trending_up),
            ],
          ),
          const SizedBox(height: 12),

          // Vario
          _SectionCard(
            title: 'Vario',
            icon: Icons.speed,
            items: [
              _StatItem('Aktuell',
                  '${provider.currentVario >= 0 ? '+' : ''}${provider.currentVario.toStringAsFixed(1)} m/s',
                  Icons.swap_vert,
                  color: provider.currentVario > 0 ? Colors.green : Colors.red),
              _StatItem('Max. Steigen', '+${flight.maxVario.toStringAsFixed(1)} m/s',
                  Icons.north, color: Colors.green),
              _StatItem('Max. Sinken', '${flight.minVario.toStringAsFixed(1)} m/s',
                  Icons.south, color: Colors.red),
              _StatItem('Ø Geschw.', '${((flight.maxSpeed / 2) * 3.6).toStringAsFixed(0)} km/h',
                  Icons.speed),
            ],
          ),
          const SizedBox(height: 12),

          // XC Score
          _SectionCard(
            title: 'XC Score',
            icon: Icons.emoji_events,
            items: [
              _StatItem('Score', '${flight.xcResult.bestScore.toStringAsFixed(2)} pt',
                  Icons.star, color: Colors.amber),
              _StatItem('Typ', flight.xcResult.bestType, Icons.category),
              _StatItem('Freie Dist.', '${flight.xcResult.freeDistance.toStringAsFixed(1)} km',
                  Icons.straighten),
              _StatItem('Dreieck',
                  flight.xcResult.faiValid
                      ? '${flight.xcResult.faiTriangle.toStringAsFixed(1)} km (FAI)'
                      : '${flight.xcResult.flatTriangle.toStringAsFixed(1)} km',
                  Icons.change_history,
                  color: flight.xcResult.faiValid ? Colors.green : null),
            ],
          ),

          // Externe Geräteanzeige
          if (provider.useExternalDevice)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.bluetooth_connected, color: Colors.blue),
                  title: Text(provider.externalDeviceService.connectedDeviceName
                      ?? 'Extern verbunden'),
                  subtitle: const Text('Externes GPS & Vario aktiv'),
                  trailing: const Icon(Icons.check_circle, color: Colors.green),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FlightButton extends StatelessWidget {
  final FlightProvider provider;
  const _FlightButton({required this.provider});

  @override
  Widget build(BuildContext context) {
    final status = provider.status;
    final isRecording = status == FlightStatus.recording ||
        status == FlightStatus.paused;

    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton.icon(
        onPressed: () async {
          if (isRecording) {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Flug beenden?'),
                content: const Text('Der Flug wird gespeichert und als IGC-Datei exportiert.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Abbrechen')),
                  ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Beenden')),
                ],
              ),
            );
            if (confirm == true) {
              final path = await provider.stopFlight();
              if (context.mounted && path != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('IGC gespeichert: $path')),
                );
              }
            }
          } else {
            try {
              await provider.startFlight();
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
                );
              }
            }
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: isRecording ? Colors.red.shade700 : Colors.green.shade700,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        icon: Icon(isRecording ? Icons.stop : Icons.flight_takeoff),
        label: Text(
          isRecording ? 'Flug beenden' : 'Flug starten',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  final List<_StatItem> items;
  const _StatGrid({required this.items});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.5,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: items
          .map((item) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      Icon(item.icon, size: 20, color: item.color ?? Colors.blue),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(item.label,
                              style: const TextStyle(
                                  color: Colors.white54, fontSize: 11)),
                          Text(item.value,
                              style: TextStyle(
                                  color: item.color ?? Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16)),
                        ],
                      ),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<_StatItem> items;
  const _SectionCard({required this.title, required this.icon, required this.items});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: Colors.blue),
                const SizedBox(width: 8),
                Text(title,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1)),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 3,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              children: items
                  .map((item) => Row(
                        children: [
                          Icon(item.icon, size: 14, color: item.color ?? Colors.white38),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(item.label,
                                    style: const TextStyle(
                                        color: Colors.white38, fontSize: 10)),
                                Text(item.value,
                                    style: TextStyle(
                                        color: item.color ?? Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14),
                                    overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ],
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  const _StatItem(this.label, this.value, this.icon, {this.color});
}
