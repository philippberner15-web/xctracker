import 'package:latlong2/latlong.dart';

/// Ein einzelner Trackpunkt eines Fluges (GPS-Fix oder externes Gerät).
class FlightPoint {
  final DateTime time;
  final LatLng position;
  final double altitudeGps;
  final double altitudeBaro;
  final double speedMs;
  final double heading;
  final double vario;
  final double accuracy;
  final String source;

  const FlightPoint({
    required this.time,
    required this.position,
    required this.altitudeGps,
    required this.altitudeBaro,
    required this.speedMs,
    required this.heading,
    required this.vario,
    required this.accuracy,
    required this.source,
  });
}
