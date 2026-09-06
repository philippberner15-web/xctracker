import 'package:latlong2/latlong.dart';
import 'flight_point.dart';
import 'xc_result.dart';
import '../services/xc_calculator.dart';

/// Ein aufgezeichneter oder importierter Flug samt laufender Statistik.
class Flight {
  final DateTime startTime;
  final List<FlightPoint> points = [];

  double totalDistanceKm = 0;
  double maxAltitude = double.negativeInfinity;
  double minAltitude = double.infinity;
  double maxVario = 0;
  double minVario = 0;
  double maxSpeed = 0;

  double _gainAltitude = 0;
  double? _lastAltForGain;

  XcResult _xcResult = XcResult.empty;
  int _xcComputedAtCount = 0;

  static const _distance = Distance();

  Flight({DateTime? startTime}) : startTime = startTime ?? DateTime.now();

  void addPoint(FlightPoint point) {
    if (points.isNotEmpty) {
      totalDistanceKm +=
          _distance.as(LengthUnit.Kilometer, points.last.position, point.position);
    }
    points.add(point);

    if (point.altitudeBaro > maxAltitude) maxAltitude = point.altitudeBaro;
    if (point.altitudeBaro < minAltitude) minAltitude = point.altitudeBaro;
    if (point.vario > maxVario) maxVario = point.vario;
    if (point.vario < minVario) minVario = point.vario;
    if (point.speedMs > maxSpeed) maxSpeed = point.speedMs;

    if (_lastAltForGain != null && point.altitudeBaro > _lastAltForGain!) {
      _gainAltitude += point.altitudeBaro - _lastAltForGain!;
    }
    _lastAltForGain = point.altitudeBaro;

    // XC-Berechnung ist teuer (O(n^3) auf einer Stichprobe) – nicht bei
    // jedem einzelnen Punkt neu ausführen, sondern nur alle 10 Punkte
    // bzw. solange der Flug noch kurz ist.
    if (points.length - _xcComputedAtCount >= 10 || points.length < 20) {
      _xcResult = XcCalculator.analyze(points);
      _xcComputedAtCount = points.length;
    }
  }

  /// Erzwingt eine (finale) Neuberechnung der XC-Wertung, z.B. nach dem
  /// Import einer kompletten IGC-Datei.
  void recomputeXc() {
    _xcResult = XcCalculator.analyze(points);
    _xcComputedAtCount = points.length;
  }

  XcResult get xcResult => _xcResult;
  double get gainAltitude => _gainAltitude;

  Duration get duration => points.isEmpty
      ? Duration.zero
      : points.last.time.difference(points.first.time);

  LatLng? get currentPosition => points.isEmpty ? null : points.last.position;
  LatLng? get launchPoint => points.isEmpty ? null : points.first.position;
  double get currentSpeed => points.isEmpty ? 0 : points.last.speedMs;
}
