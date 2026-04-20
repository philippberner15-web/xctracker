import 'package:flutter/material.dart';
import '../services/flight_provider.dart';
import '../services/external_device_service.dart';

/// BLE-Geräte-Scan und Verbindungsscreen
class DeviceScanScreen extends StatefulWidget {
  final FlightProvider provider;
  const DeviceScanScreen({super.key, required this.provider});

  @override
  State<DeviceScanScreen> createState() => _DeviceScanScreenState();
}

class _DeviceScanScreenState extends State<DeviceScanScreen> {
  List<ExternalDevice> _foundDevices = [];
  bool _scanning = false;
  String? _connecting;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startScan();
    widget.provider.externalDeviceService.foundDevicesStream.listen((devices) {
      if (mounted) setState(() => _foundDevices = devices);
    });
  }

  Future<void> _startScan() async {
    setState(() {
      _scanning = true;
      _foundDevices = [];
      _error = null;
    });
    try {
      await widget.provider.externalDeviceService.startScan(
        timeout: const Duration(seconds: 15),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
    if (mounted) setState(() => _scanning = false);
  }

  Future<void> _connectTo(ExternalDevice device) async {
    setState(() => _connecting = device.device.remoteId.str);
    try {
      await widget.provider.externalDeviceService.connect(device);
      widget.provider.setUseExternalDevice(true);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _connecting = null;
          _error = 'Verbindung fehlgeschlagen: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    widget.provider.externalDeviceService.stopScan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gerät verbinden'),
        actions: [
          if (!_scanning)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _startScan,
              tooltip: 'Erneut suchen',
            ),
        ],
      ),
      body: Column(
        children: [
          // Status-Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            color: const Color(0xFF161B22),
            child: Row(
              children: [
                if (_scanning)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(Icons.bluetooth_searching, color: Colors.blue),
                const SizedBox(width: 12),
                Text(
                  _scanning
                      ? 'Suche nach Geräten...'
                      : '${_foundDevices.length} Gerät(e) gefunden',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),

          // Kompatible Geräte
          if (_foundDevices.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'KOMPATIBLE GERÄTE',
                  style: TextStyle(
                      color: Colors.blue, fontSize: 11, letterSpacing: 1.5),
                ),
              ),
            ),
            ..._foundDevices.map((device) => _DeviceTile(
                  device: device,
                  isConnecting: _connecting == device.device.remoteId.str,
                  onConnect: () => _connectTo(device),
                )),
          ] else if (!_scanning)
            const Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bluetooth_disabled, size: 64, color: Colors.white24),
                    SizedBox(height: 16),
                    Text(
                      'Keine kompatiblen Geräte gefunden',
                      style: TextStyle(color: Colors.white54),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Stelle sicher, dass Bluetooth aktiviert ist\n'
                      'und dein Gerät eingeschaltet ist.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white38, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),

          // Fehler
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade900.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade800),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_error!,
                          style: const TextStyle(color: Colors.red, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),

          // Hinweis: Unterstützte Geräte
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Unterstützte Geräte: Skytraxx Ultrabip, BlueFlyVario, '
              'Flytec/Flymaster, XCTracer, generische NMEA-BLE-Geräte',
              style: TextStyle(color: Colors.white30, fontSize: 11),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final ExternalDevice device;
  final bool isConnecting;
  final VoidCallback onConnect;

  const _DeviceTile({
    required this.device,
    required this.isConnecting,
    required this.onConnect,
  });

  IconData get _typeIcon {
    switch (device.type) {
      case DeviceType.ultrabip: return Icons.speed;
      case DeviceType.skytraxx: return Icons.flight;
      case DeviceType.flytec:   return Icons.compass_calibration;
      case DeviceType.bGps:     return Icons.gps_fixed;
      default:                  return Icons.bluetooth;
    }
  }

  String get _typeName {
    switch (device.type) {
      case DeviceType.ultrabip: return 'Skytraxx Ultrabip';
      case DeviceType.skytraxx: return 'Skytraxx';
      case DeviceType.flytec:   return 'Flytec / Flymaster';
      case DeviceType.bGps:     return 'BlueFlyVario / BLE GPS';
      default:                  return 'NMEA-BLE-Gerät';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.blue.shade900,
          child: Icon(_typeIcon, color: Colors.blue),
        ),
        title: Text(device.name,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(_typeName,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        trailing: isConnecting
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : ElevatedButton(
                onPressed: onConnect,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                ),
                child: const Text('Verbinden'),
              ),
      ),
    );
  }
}
