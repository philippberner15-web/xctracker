import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/airspace.dart';

class AirspaceWarning {
  final String description;
  const AirspaceWarning(this.description);
}

/// Lädt Lufträume von der openAIP-API und prüft die aktuelle Position
/// dagegen. Ohne API-Key bleibt die Liste leer – die App funktioniert
/// auch ohne Luftraumdaten.
class AirspaceService {
  List<Airspace> airspaces = [];
  String? apiKey;

  Future<void> loadNear(LatLng center, {double radiusKm = 60}) async {
    if (apiKey == null || apiKey!.isEmpty) return;
    try {
      final uri = Uri.parse('https://api.core.openaip.net/api/airspaces').replace(
        queryParameters: {
          'pos': '${center.latitude},${center.longitude}',
          'dist': '${(radiusKm * 1000).round()}',
        },
      );
      final response = await http.get(uri, headers: {'x-openaip-api-key': apiKey!});
      if (response.statusCode != 200) return;

      final data = json.decode(response.body) as Map<String, dynamic>;
      final items = (data['items'] as List?) ?? [];
      airspaces = items.map(_parseAirspace).whereType<Airspace>().toList();
    } catch (_) {
      // Netzwerkfehler ignorieren.
    }
  }

  Airspace? _parseAirspace(dynamic item) {
    try {
      final coordinates = item['geometry']['coordinates'][0] as List;
      final polygon = coordinates
          .map<LatLng>((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
          .toList();
      return Airspace(
        name: item['name']?.toString() ?? '–',
        airClass: (item['icaoClass'] ?? item['type'])?.toString() ?? '–',
        floor: _formatLimit(item['lowerLimit']),
        ceiling: _formatLimit(item['upperLimit']),
        polygon: polygon,
      );
    } catch (_) {
      return null;
    }
  }

  String _formatLimit(dynamic limit) {
    if (limit == null) return '–';
    final value = limit['value'];
    final unit = limit['unit'] == 1 ? 'ft' : 'm';
    final ref = limit['referenceDatum'] ?? '';
    return '$value$unit $ref'.trim();
  }

  List<AirspaceWarning> checkWarnings(LatLng position, double altitude) {
    final warnings = <AirspaceWarning>[];
    for (final a in airspaces) {
      if (_isInsidePolygon(position, a.polygon)) {
        warnings.add(AirspaceWarning('${a.name}: ${a.floor} – ${a.ceiling}'));
      }
    }
    return warnings;
  }

  bool _isInsidePolygon(LatLng point, List<LatLng> polygon) {
    if (polygon.length < 3) return false;
    var inside = false;
    for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final xi = polygon[i].longitude, yi = polygon[i].latitude;
      final xj = polygon[j].longitude, yj = polygon[j].latitude;
      final intersect = ((yi > point.latitude) != (yj > point.latitude)) &&
          (point.longitude < (xj - xi) * (point.latitude - yi) / (yj - yi) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }
}
