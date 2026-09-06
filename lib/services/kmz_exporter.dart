import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import '../models/flight.dart';
import '../models/flight_point.dart';

/// Erzeugt eine KMZ-Datei (gezippte KML) aus einem Flug – der Track wird
/// je nach Steigwert eingefärbt (Steigen/Sinken/Gleiten), analog zur
/// klassischen igc2kmz-Ausgabe, und lässt sich in Google Earth öffnen.
class KmzExporter {
  static Future<String> export(Flight flight, {String name = 'Flug'}) async {
    final kml = _buildKml(flight, name);

    final bytes = Uint8List.fromList(utf8.encode(kml));
    final archive = Archive()..addFile(ArchiveFile('doc.kml', bytes.length, bytes));
    final zipData = ZipEncoder().encode(archive)!;

    final dir = await getApplicationDocumentsDirectory();
    final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final fileName = '${safeName}_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.kmz';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(zipData);
    return file.path;
  }

  static String _buildKml(Flight flight, String name) {
    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<kml xmlns="http://www.opengis.net/kml/2.2">')
      ..writeln('<Document><name>${_escape(name)}</name>')
      ..writeln(_style('climb', 'ff00ff00'))
      ..writeln(_style('sink', 'ff0000ff'))
      ..writeln(_style('cruise', 'ffff8800'));

    final points = flight.points;
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final styleUrl = curr.vario > 0.5
          ? '#climb'
          : curr.vario < -1.5
              ? '#sink'
              : '#cruise';

      buffer
        ..writeln('<Placemark><styleUrl>$styleUrl</styleUrl>')
        ..writeln('<LineString><altitudeMode>absolute</altitudeMode><coordinates>')
        ..writeln('${prev.position.longitude},${prev.position.latitude},${prev.altitudeGps} '
            '${curr.position.longitude},${curr.position.latitude},${curr.altitudeGps}')
        ..writeln('</coordinates></LineString></Placemark>');
    }

    if (points.isNotEmpty) {
      buffer
        ..writeln(_placemark('Start', points.first))
        ..writeln(_placemark('Landung', points.last));
    }

    buffer.writeln('</Document></kml>');
    return buffer.toString();
  }

  static String _style(String id, String colorAbgr) {
    return '<Style id="$id"><LineStyle><color>$colorAbgr</color><width>3</width></LineStyle></Style>';
  }

  static String _placemark(String label, FlightPoint point) {
    return '<Placemark><name>$label</name><Point><coordinates>'
        '${point.position.longitude},${point.position.latitude},${point.altitudeGps}'
        '</coordinates></Point></Placemark>';
  }

  static String _escape(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
}
