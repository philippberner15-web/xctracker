import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../models/flight_point.dart';

class GpsService {
  StreamController<FlightPoint>? _controller;
  StreamSubscription<Position>? _positionSub;
  DateTime? _lastTime;
  double _lastAlt = 0;

  Stream<FlightPoint>? get stream => _controller?.stream;

  /// Startet GPS-Tracking (intern)
  Future<void> start() async {
    await _checkPermission();

    _controller = StreamController<FlightPoint>.broadcast();

    const settings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 0,    // Jeden Fix verarbeiten
    );

    _positionSub = Geolocator.getPositionStream(locationSettings: settings)
        .listen(_onPosition, onError: (e) => _controller?.addError(e));
  }

  void _onPosition(Position pos) {
    final now = DateTime.now();
    double vario = 0;
    if (_lastTime != null && _lastAlt != 0) {
      final dt = now.difference(_lastTime!).inMilliseconds / 1000.0;
      if (dt > 0.1) {
        vario = (pos.altitude - _lastAlt) / dt;
        // Clamp unrealistische Werte
        vario = vario.clamp(-20.0, 20.0);
      }
    }
    _lastTime = now;
    _lastAlt = pos.altitude;

    final point = FlightPoint(
      time: now,
      position: LatLng(pos.latitude, pos.longitude),
      altitudeGps: pos.altitude,
      altitudeBaro: pos.altitude, // Fallback: GPS-Höhe
      speedMs: pos.speed.clamp(0, 100),
      heading: pos.heading,
      vario: vario,
      accuracy: pos.accuracy,
      source: 'gps_internal',
    );

    _controller?.add(point);
  }

  Future<void> stop() async {
    await _positionSub?.cancel();
    await _controller?.close();
    _positionSub = null;
    _controller = null;
    _lastTime = null;
    _lastAlt = 0;
  }

  Future<LatLng?> getCurrentPosition() async {
    await _checkPermission();
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );
      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<void> _checkPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('GPS ist deaktiviert. Bitte aktiviere GPS in den Einstellungen.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('GPS-Berechtigung verweigert.');
      }
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception('GPS-Berechtigung dauerhaft verweigert. Bitte in den App-Einstellungen aktivieren.');
    }
  }
}
