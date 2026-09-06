import 'package:latlong2/latlong.dart';

/// Ergebnis der XC-Streckenwertung für einen Flug.
class XcResult {
  final double freeDistance;
  final double outAndReturn;
  final double flatTriangle;
  final double faiTriangle;
  final bool faiValid;
  final List<LatLng> trianglePoints;
  final double bestScore;
  final String bestType;

  const XcResult({
    required this.freeDistance,
    required this.outAndReturn,
    required this.flatTriangle,
    required this.faiTriangle,
    required this.faiValid,
    required this.trianglePoints,
    required this.bestScore,
    required this.bestType,
  });

  static const empty = XcResult(
    freeDistance: 0,
    outAndReturn: 0,
    flatTriangle: 0,
    faiTriangle: 0,
    faiValid: false,
    trianglePoints: [],
    bestScore: 0,
    bestType: '–',
  );
}
