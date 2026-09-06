import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/flight.dart';
import '../models/flight_point.dart';
import 'airspace_service.dart';
import 'external_device_service.dart';
import 'gps_service.dart';
import 'igc_writer.dart';
import 'live_tracking_service.dart';

enum FlightStatus { idle, recording, paused, finished }

/// Zentraler App-State: verwaltet den aktuellen Flug, die Datenquelle
/// (internes GPS oder externes BLE-Gerät) und die Einstellungen.
class FlightProvider extends ChangeNotifier {
  final GpsService gpsService = GpsService();
  final ExternalDeviceService externalDeviceService = ExternalDeviceService();
  final AirspaceService airspaceService = AirspaceService();
  final LiveTrackingService _liveTracking = LiveTrackingService();

  FlightStatus status = FlightStatus.idle;
  Flight? currentFlight;

  double currentAltBaro = 0;
  double currentVario = 0;

  bool useExternalDevice = false;
  bool liveTrackingEnabled = false;
  String pilotName = '';
  String glider = '';

  String _trackingKey = '';
  String _trackingServer = 'https://livetrack24.com';

  List<AirspaceWarning> airspaceWarnings = [];

  StreamSubscription<FlightPoint>? _pointSub;

  FlightProvider() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    pilotName = prefs.getString('pilotName') ?? '';
    glider = prefs.getString('glider') ?? '';
    liveTrackingEnabled = prefs.getBool('liveTracking') ?? false;
    _trackingKey = prefs.getString('trackingKey') ?? '';
    _trackingServer = prefs.getString('trackingServer') ?? _trackingServer;
    airspaceService.apiKey = prefs.getString('openAipKey');
    notifyListeners();
  }

  Future<void> saveSettings({
    String? pilotName,
    String? glider,
    bool? liveTracking,
    String? trackingKey,
    String? trackingServer,
    String? openAipKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (pilotName != null) {
      this.pilotName = pilotName;
      await prefs.setString('pilotName', pilotName);
    }
    if (glider != null) {
      this.glider = glider;
      await prefs.setString('glider', glider);
    }
    if (liveTracking != null) {
      liveTrackingEnabled = liveTracking;
      await prefs.setBool('liveTracking', liveTracking);
    }
    if (trackingKey != null) {
      _trackingKey = trackingKey;
      await prefs.setString('trackingKey', trackingKey);
    }
    if (trackingServer != null) {
      _trackingServer = trackingServer;
      await prefs.setString('trackingServer', trackingServer);
    }
    if (openAipKey != null) {
      airspaceService.apiKey = openAipKey;
      await prefs.setString('openAipKey', openAipKey);
    }

    notifyListeners();
  }

  void setUseExternalDevice(bool value) {
    useExternalDevice = value;
    if (status == FlightStatus.recording || status == FlightStatus.paused) {
      _subscribeToActiveSource();
    }
    notifyListeners();
  }

  Future<void> startFlight() async {
    if (useExternalDevice && !externalDeviceService.isConnected) {
      throw Exception('Kein externes Gerät verbunden.');
    }
    if (!useExternalDevice) {
      await gpsService.start();
    }

    currentFlight = Flight();
    status = FlightStatus.recording;
    await WakelockPlus.enable();
    _subscribeToActiveSource();
    notifyListeners();
  }

  void _subscribeToActiveSource() {
    _pointSub?.cancel();
    final stream = useExternalDevice ? externalDeviceService.dataStream : gpsService.stream;
    _pointSub = stream?.listen(_onPoint);
  }

  void _onPoint(FlightPoint point) {
    if (status != FlightStatus.recording) return;

    currentFlight?.addPoint(point);
    currentAltBaro = point.altitudeBaro;
    currentVario = point.vario;
    airspaceWarnings = airspaceService.checkWarnings(point.position, point.altitudeBaro);

    if (liveTrackingEnabled && _trackingKey.isNotEmpty) {
      _liveTracking.sendPoint(server: _trackingServer, key: _trackingKey, point: point);
    }

    notifyListeners();
  }

  void togglePause() {
    if (status == FlightStatus.recording) {
      status = FlightStatus.paused;
      _pointSub?.pause();
    } else if (status == FlightStatus.paused) {
      status = FlightStatus.recording;
      _pointSub?.resume();
    }
    notifyListeners();
  }

  Future<String?> stopFlight() async {
    await _pointSub?.cancel();
    _pointSub = null;
    await gpsService.stop();
    await WakelockPlus.disable();

    status = FlightStatus.finished;
    notifyListeners();

    final flight = currentFlight;
    if (flight == null || flight.points.length < 2) return null;

    flight.recomputeXc();
    return IgcWriter.write(flight: flight, pilotName: pilotName, glider: glider);
  }

  @override
  void dispose() {
    _pointSub?.cancel();
    gpsService.stop();
    externalDeviceService.dispose();
    super.dispose();
  }
}
