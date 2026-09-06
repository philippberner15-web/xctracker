import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../models/flight_point.dart';
import '../models/xc_result.dart';

/// Vereinfachte XC-Streckenwertung angelehnt an die FAI/DHV-Regeln
/// (freie Distanz, Strecke & Rückkehr, flaches und FAI-Dreieck).
///
/// Die vollständige Optimierung (wie z.B. beim Online-Contest) ist
/// NP-schwer; für eine performante Berechnung auf dem Gerät wird der
/// Track auf eine Stichprobe reduziert und darüber eine Näherung
/// bestimmt.
class XcCalculator {
  static const _distance = Distance();
  static const int _maxSamples = 80;
  static const int _maxTrianglePoints = 40;

  static XcResult analyze(List<FlightPoint> points) {
    if (points.length < 3) return XcResult.empty;

    final samples = _sample(points);
    final positions = samples.map((p) => p.position).toList();

    final free = _freeDistance(positions);
    final oar = _outAndReturn(positions);
    final triangle = _bestTriangle(positions);

    final candidates = <MapEntry<String, double>>[
      MapEntry('Freie Distanz', free * 1.0),
      MapEntry('Strecke & Rückkehr', oar * 1.2),
      MapEntry('Flaches Dreieck', triangle.flatKm * 1.2),
      if (triangle.faiValid) MapEntry('FAI-Dreieck', triangle.faiKm * 1.4),
    ];
    candidates.sort((a, b) => b.value.compareTo(a.value));
    final best = candidates.first;

    return XcResult(
      freeDistance: free,
      outAndReturn: oar,
      flatTriangle: triangle.flatKm,
      faiTriangle: triangle.faiKm,
      faiValid: triangle.faiValid,
      trianglePoints: triangle.points,
      bestScore: best.value,
      bestType: best.key,
    );
  }

  static List<FlightPoint> _sample(List<FlightPoint> points) {
    if (points.length <= _maxSamples) return points;
    final step = points.length / _maxSamples;
    final result = <FlightPoint>[];
    for (double i = 0; i < points.length; i += step) {
      result.add(points[i.floor()]);
    }
    if (!identical(result.last, points.last)) result.add(points.last);
    return result;
  }

  static double _km(LatLng a, LatLng b) => _distance.as(LengthUnit.Kilometer, a, b);

  /// Größte Entfernung zwischen zwei Punkten des Tracks als Näherung
  /// der freien Distanz.
  static double _freeDistance(List<LatLng> pts) {
    double best = 0;
    for (var i = 0; i < pts.length; i++) {
      for (var j = i + 1; j < pts.length; j++) {
        final d = _km(pts[i], pts[j]);
        if (d > best) best = d;
      }
    }
    return best;
  }

  /// Weiteste Entfernung vom Startpunkt, verdoppelt (Hin- und Rückflug).
  static double _outAndReturn(List<LatLng> pts) {
    if (pts.isEmpty) return 0;
    final launch = pts.first;
    double best = 0;
    for (final p in pts) {
      final d = _km(launch, p);
      if (d > best) best = d;
    }
    return best * 2;
  }

  static _TriangleResult _bestTriangle(List<LatLng> pts) {
    if (pts.length < 3) return _TriangleResult.empty;

    final tri = pts.length > _maxTrianglePoints ? _thin(pts, _maxTrianglePoints) : pts;

    double bestPerimeter = 0;
    List<LatLng> bestPoints = [];
    double bestShortestRatio = 0;

    for (var i = 0; i < tri.length; i++) {
      for (var j = i + 1; j < tri.length; j++) {
        final ab = _km(tri[i], tri[j]);
        for (var k = j + 1; k < tri.length; k++) {
          final bc = _km(tri[j], tri[k]);
          final ca = _km(tri[k], tri[i]);
          final perimeter = ab + bc + ca;
          if (perimeter > bestPerimeter) {
            bestPerimeter = perimeter;
            bestPoints = [tri[i], tri[j], tri[k]];
            bestShortestRatio = [ab, bc, ca].reduce(math.min) / perimeter;
          }
        }
      }
    }

    // FAI-Regel: der kürzeste Schenkel muss mindestens 28% des
    // Gesamtumfangs betragen.
    final faiValid = bestShortestRatio >= 0.28;
    return _TriangleResult(
      flatKm: bestPerimeter,
      faiKm: faiValid ? bestPerimeter : 0,
      faiValid: faiValid,
      points: bestPoints,
    );
  }

  static List<LatLng> _thin(List<LatLng> pts, int count) {
    final step = pts.length / count;
    final result = <LatLng>[];
    for (double i = 0; i < pts.length; i += step) {
      result.add(pts[i.floor()]);
    }
    return result;
  }
}

class _TriangleResult {
  final double flatKm;
  final double faiKm;
  final bool faiValid;
  final List<LatLng> points;

  const _TriangleResult({
    required this.flatKm,
    required this.faiKm,
    required this.faiValid,
    required this.points,
  });

  static const empty = _TriangleResult(flatKm: 0, faiKm: 0, faiValid: false, points: []);
}
