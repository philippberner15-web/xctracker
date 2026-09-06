import 'package:http/http.dart' as http;
import '../models/flight_point.dart';

/// Sendet Positionsdaten periodisch an einen Live-Tracking-Server.
/// Das genaue Payload-Format hängt vom jeweiligen Anbieter ab – bei Bedarf
/// hier an das API-Format des konkreten Servers (z.B. LiveTrack24) anpassen.
class LiveTrackingService {
  DateTime? _lastSent;

  Future<void> sendPoint({
    required String server,
    required String key,
    required FlightPoint point,
  }) async {
    final now = DateTime.now();
    if (_lastSent != null && now.difference(_lastSent!) < const Duration(seconds: 10)) {
      return;
    }
    _lastSent = now;

    try {
      final uri = Uri.parse(server).replace(queryParameters: {
        'key': key,
        'lat': point.position.latitude.toStringAsFixed(6),
        'lon': point.position.longitude.toStringAsFixed(6),
        'alt': point.altitudeBaro.round().toString(),
        'speed': point.speedMs.toStringAsFixed(1),
        'time': point.time.toUtc().toIso8601String(),
      });
      await http.get(uri).timeout(const Duration(seconds: 8));
    } catch (_) {
      // Live-Tracking ist best-effort – Fehler brechen die Aufzeichnung nicht ab.
    }
  }
}
