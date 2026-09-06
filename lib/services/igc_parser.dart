import 'package:latlong2/latlong.dart';
import '../models/flight.dart';
import '../models/flight_point.dart';

/// Liest IGC-Dateien ein (B-Records) und baut daraus einen [Flight] auf,
/// inklusive Vario-Berechnung aus den Höhenänderungen zwischen den Fixes.
/// Das ist der Kern der "igc2kmz"-Funktionalität: eine bestehende
/// Flugaufzeichnung importieren und auswerten, statt sie live selbst
/// aufzuzeichnen.
class IgcParser {
  static Flight parse(String content) {
    final lines = content.split(RegExp(r'\r?\n'));
    final flight = Flight();

    DateTime? date;
    double? lastAlt;
    DateTime? lastTime;

    for (final line in lines) {
      if (line.startsWith('HFDTE')) {
        date = _parseDate(line);
      } else if (line.startsWith('B') && line.length >= 35) {
        final record = _parseBRecord(line, date ?? DateTime.now().toUtc());
        if (record == null) continue;

        double vario = 0;
        if (lastAlt != null && lastTime != null) {
          final dt = record.time.difference(lastTime).inMilliseconds / 1000.0;
          if (dt > 0) vario = ((record.altitudeBaro - lastAlt) / dt).clamp(-30.0, 30.0);
        }
        lastAlt = record.altitudeBaro;
        lastTime = record.time;

        flight.addPoint(FlightPoint(
          time: record.time,
          position: record.position,
          altitudeGps: record.altitudeGps,
          altitudeBaro: record.altitudeBaro,
          speedMs: 0,
          heading: 0,
          vario: vario,
          accuracy: 5,
          source: 'igc_import',
        ));
      }
    }

    flight.recomputeXc();
    return flight;
  }

  static DateTime? _parseDate(String line) {
    if (line.length < 11) return null;
    final digits = line.substring(5, 11);
    final day = int.tryParse(digits.substring(0, 2));
    final month = int.tryParse(digits.substring(2, 4));
    var year = int.tryParse(digits.substring(4, 6));
    if (day == null || month == null || year == null) return null;
    year += year < 70 ? 2000 : 1900;
    try {
      return DateTime.utc(year, month, day);
    } catch (_) {
      return null;
    }
  }

  static _BRecord? _parseBRecord(String line, DateTime date) {
    try {
      final hh = int.parse(line.substring(1, 3));
      final mm = int.parse(line.substring(3, 5));
      final ss = int.parse(line.substring(5, 7));
      final time = DateTime.utc(date.year, date.month, date.day, hh, mm, ss);

      final lat = _parseLat(line.substring(7, 15));
      final lon = _parseLon(line.substring(15, 24));
      final altBaro = double.parse(line.substring(25, 30));
      final altGps = double.parse(line.substring(30, 35));

      return _BRecord(time, LatLng(lat, lon), altBaro, altGps);
    } catch (_) {
      return null;
    }
  }

  static double _parseLat(String raw) {
    final degrees = int.parse(raw.substring(0, 2));
    final minutes = int.parse(raw.substring(2, 4));
    final minutesFraction = int.parse(raw.substring(4, 7));
    final hemisphere = raw.substring(7, 8);
    var value = degrees + (minutes + minutesFraction / 1000.0) / 60.0;
    if (hemisphere == 'S') value = -value;
    return value;
  }

  static double _parseLon(String raw) {
    final degrees = int.parse(raw.substring(0, 3));
    final minutes = int.parse(raw.substring(3, 5));
    final minutesFraction = int.parse(raw.substring(5, 8));
    final hemisphere = raw.substring(8, 9);
    var value = degrees + (minutes + minutesFraction / 1000.0) / 60.0;
    if (hemisphere == 'W') value = -value;
    return value;
  }
}

class _BRecord {
  final DateTime time;
  final LatLng position;
  final double altitudeBaro;
  final double altitudeGps;

  const _BRecord(this.time, this.position, this.altitudeBaro, this.altitudeGps);
}
