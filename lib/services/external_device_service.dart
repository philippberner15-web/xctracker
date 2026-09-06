import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:latlong2/latlong.dart';
import '../models/flight_point.dart';

enum DeviceType { ultrabip, skytraxx, flytec, bGps, generic }

class ExternalDevice {
  final BluetoothDevice device;
  final String name;
  final DeviceType type;

  const ExternalDevice({required this.device, required this.name, required this.type});
}

/// Nordic UART Service – wird von den meisten NMEA-über-BLE-Fluginstrumenten
/// (BlueFlyVario, Skytraxx, XCTracer, ...) für die Datenübertragung genutzt.
const _uartServiceUuid = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
const _uartTxCharUuid = '6e400003-b5a3-f393-e0a9-e50e24dcca9e';

/// Scannt nach kompatiblen Bluetooth-LE-Fluginstrumenten, verbindet sich
/// und wandelt deren NMEA-Sätze (GGA für Position, LK8EX1 für Vario) in
/// [FlightPoint]s um.
class ExternalDeviceService {
  final _foundController = StreamController<List<ExternalDevice>>.broadcast();
  final _dataController = StreamController<FlightPoint>.broadcast();
  final List<ExternalDevice> _found = [];

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<List<int>>? _notifySub;
  BluetoothDevice? _connected;
  String _buffer = '';

  double? _lastLat;
  double? _lastLon;
  double? _lastGpsAlt;
  double _lastBaroAlt = 0;
  double _lastVario = 0;

  Stream<List<ExternalDevice>> get foundDevicesStream => _foundController.stream;
  Stream<FlightPoint> get dataStream => _dataController.stream;

  bool get isConnected => _connected != null;
  String? get connectedDeviceName =>
      (_connected != null && _connected!.platformName.isNotEmpty) ? _connected!.platformName : null;

  Future<void> startScan({Duration timeout = const Duration(seconds: 10)}) async {
    _found.clear();
    _foundController.add(List.of(_found));

    await _scanSub?.cancel();
    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        final name =
            r.device.platformName.isNotEmpty ? r.device.platformName : r.advertisementData.advName;
        if (name.isEmpty) continue;
        if (_found.any((d) => d.device.remoteId == r.device.remoteId)) continue;
        _found.add(ExternalDevice(device: r.device, name: name, type: _classify(name)));
      }
      _foundController.add(List.of(_found));
    });

    await FlutterBluePlus.startScan(timeout: timeout);
  }

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
    await _scanSub?.cancel();
    _scanSub = null;
  }

  DeviceType _classify(String name) {
    final n = name.toLowerCase();
    if (n.contains('ultrabip')) return DeviceType.ultrabip;
    if (n.contains('skytraxx')) return DeviceType.skytraxx;
    if (n.contains('flytec') || n.contains('flymaster')) return DeviceType.flytec;
    if (n.contains('bluefly') || n.contains('bgps') || n.contains('xctracer')) {
      return DeviceType.bGps;
    }
    return DeviceType.generic;
  }

  Future<void> connect(ExternalDevice device) async {
    await stopScan();
    await device.device.connect(timeout: const Duration(seconds: 10));

    final services = await device.device.discoverServices();
    for (final service in services) {
      if (service.uuid.toString().toLowerCase() != _uartServiceUuid) continue;
      for (final characteristic in service.characteristics) {
        if (characteristic.uuid.toString().toLowerCase() != _uartTxCharUuid) continue;
        await characteristic.setNotifyValue(true);
        _notifySub = characteristic.lastValueStream.listen(_onData);
      }
    }

    _connected = device.device;
  }

  Future<void> disconnect() async {
    await _notifySub?.cancel();
    _notifySub = null;
    await _connected?.disconnect();
    _connected = null;
  }

  void _onData(List<int> bytes) {
    _buffer += utf8.decode(bytes, allowMalformed: true);
    final lines = _buffer.split('\n');
    _buffer = lines.removeLast();
    for (final line in lines) {
      _parseNmea(line.trim());
    }
  }

  void _parseNmea(String line) {
    if (!line.startsWith('\$')) return;
    final body = line.split('*').first;
    final fields = body.split(',');
    final sentence = fields.first.replaceFirst('\$', '');

    if (sentence.length >= 3 && sentence.substring(sentence.length - 3) == 'GGA' && fields.length >= 10) {
      final lat = _toDecimal(fields[2], fields[3]);
      final lon = _toDecimal(fields[4], fields[5]);
      final alt = double.tryParse(fields[9]);
      if (lat != null) _lastLat = lat;
      if (lon != null) _lastLon = lon;
      if (alt != null) _lastGpsAlt = alt;
      _emit();
    } else if (sentence == 'LK8EX1' && fields.length >= 4) {
      // $LK8EX1,pressure_Pa,altitude_m,vario_cm/s,temperature,battery*CS
      final alt = double.tryParse(fields[2]);
      final varioCms = double.tryParse(fields[3]);
      if (alt != null && alt.abs() < 999999) _lastBaroAlt = alt;
      if (varioCms != null && varioCms.abs() < 999999) _lastVario = varioCms / 100.0;
      _emit();
    }
  }

  double? _toDecimal(String raw, String hemisphere) {
    if (raw.isEmpty) return null;
    final dotIndex = raw.indexOf('.');
    if (dotIndex < 2) return null;
    final degreeLength = dotIndex - 2;
    final degrees = double.tryParse(raw.substring(0, degreeLength));
    final minutes = double.tryParse(raw.substring(degreeLength));
    if (degrees == null || minutes == null) return null;
    var value = degrees + minutes / 60.0;
    if (hemisphere == 'S' || hemisphere == 'W') value = -value;
    return value;
  }

  void _emit() {
    if (_lastLat == null || _lastLon == null) return;
    _dataController.add(FlightPoint(
      time: DateTime.now(),
      position: LatLng(_lastLat!, _lastLon!),
      altitudeGps: _lastGpsAlt ?? _lastBaroAlt,
      altitudeBaro: _lastBaroAlt != 0 ? _lastBaroAlt : (_lastGpsAlt ?? 0),
      speedMs: 0,
      heading: 0,
      vario: _lastVario,
      accuracy: 5,
      source: 'external_ble',
    ));
  }

  void dispose() {
    _foundController.close();
    _dataController.close();
  }
}
