import 'package:latlong2/latlong.dart';

/// Ein Luftraum-Polygon mit Klassifizierung und Höhengrenzen.
class Airspace {
  final String name;
  final String airClass;
  final String floor;
  final String ceiling;
  final List<LatLng> polygon;

  const Airspace({
    required this.name,
    required this.airClass,
    required this.floor,
    required this.ceiling,
    required this.polygon,
  });

  static const Map<String, int> classColors = {
    'A': 0xFFE53935,
    'B': 0xFFE53935,
    'C': 0xFFFB8C00,
    'D': 0xFFFDD835,
    'E': 0xFF43A047,
    'RESTRICTED': 0xFFD81B60,
    'DANGER': 0xFFD81B60,
    'PROHIBITED': 0xFFD81B60,
    'CTR': 0xFF1E88E5,
    'TMZ': 0xFF8E24AA,
  };
}
