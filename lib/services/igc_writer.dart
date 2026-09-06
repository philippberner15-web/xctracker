import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import '../models/flight.dart';

/// Schreibt einen aufgezeichneten Flug als IGC-Datei (B-Records gemäß der
/// IGC "GNSS Flight Recorder Specification").
class IgcWriter {
  static Future<String> write({
    required Flight flight,
    required String pilotName,
    required String glider,
  }) async {
    if (flight.points.isEmpty) {
      throw ArgumentError('Flug enthält keine Trackpunkte.');
    }

    final date = flight.points.first.time.toUtc();
    final buffer = StringBuffer()
      ..writeln('AXCT001Flight logged by XCTracker')
      ..writeln('HFDTE${DateFormat('ddMMyy').format(date)}')
      ..writeln('HFPLTPILOTINCHARGE:$pilotName')
      ..writeln('HFGTYGLIDERTYPE:$glider');

    for (final p in flight.points) {
      final t = p.time.toUtc();
      final time = DateFormat('HHmmss').format(t);
      final lat = _formatLat(p.position.latitude);
      final lon = _formatLon(p.position.longitude);
      final altBaro = p.altitudeBaro.round().abs().toString().padLeft(5, '0');
      final altGps = p.altitudeGps.round().abs().toString().padLeft(5, '0');
      buffer.writeln('B$time${lat}${lon}A$altBaro$altGps');
    }

    final dir = await getApplicationDocumentsDirectory();
    final fileName = 'flight_${DateFormat('yyyyMMdd_HHmmss').format(date)}.igc';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(buffer.toString());
    return file.path;
  }

  static String _formatLat(double lat) {
    final hemisphere = lat >= 0 ? 'N' : 'S';
    final abs = lat.abs();
    final degrees = abs.floor();
    final minutes = (abs - degrees) * 60;
    return '${degrees.toString().padLeft(2, '0')}'
        '${minutes.floor().toString().padLeft(2, '0')}'
        '${((minutes - minutes.floor()) * 1000).round().toString().padLeft(3, '0')}'
        '$hemisphere';
  }

  static String _formatLon(double lon) {
    final hemisphere = lon >= 0 ? 'E' : 'W';
    final abs = lon.abs();
    final degrees = abs.floor();
    final minutes = (abs - degrees) * 60;
    return '${degrees.toString().padLeft(3, '0')}'
        '${minutes.floor().toString().padLeft(2, '0')}'
        '${((minutes - minutes.floor()) * 1000).round().toString().padLeft(3, '0')}'
        '$hemisphere';
  }
}
