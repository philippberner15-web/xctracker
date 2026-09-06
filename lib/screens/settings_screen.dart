import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/flight_provider.dart';
import 'device_scan_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _pilotCtrl;
  late TextEditingController _gliderCtrl;
  late TextEditingController _trackingKeyCtrl;
  late TextEditingController _trackingServerCtrl;

  @override
  void initState() {
    super.initState();
    final provider = context.read<FlightProvider>();
    _pilotCtrl = TextEditingController(text: provider.pilotName);
    _gliderCtrl = TextEditingController(text: provider.glider);
    _trackingKeyCtrl = TextEditingController();
    _trackingServerCtrl = TextEditingController(text: 'https://livetrack24.com');
  }

  @override
  void dispose() {
    _pilotCtrl.dispose();
    _gliderCtrl.dispose();
    _trackingKeyCtrl.dispose();
    _trackingServerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FlightProvider>(
      builder: (context, provider, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Einstellungen')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // === PILOT ===
              _SectionHeader(title: 'Pilot', icon: Icons.person),
              _InputTile(
                controller: _pilotCtrl,
                label: 'Piloten-Name',
                icon: Icons.badge,
                onChanged: (v) => provider.saveSettings(pilotName: v),
              ),
              const SizedBox(height: 8),
              _InputTile(
                controller: _gliderCtrl,
                label: 'Schirm / Gleitschirm',
                icon: Icons.paragliding,
                onChanged: (v) => provider.saveSettings(glider: v),
              ),
              const SizedBox(height: 20),

              // === EXTERNES GERÄT ===
              _SectionHeader(title: 'Externes Gerät', icon: Icons.bluetooth),
              _DeviceSection(provider: provider),
              const SizedBox(height: 20),

              // === LIVE TRACKING ===
              _SectionHeader(title: 'Live-Tracking', icon: Icons.share_location),
              Card(
                child: SwitchListTile(
                  title: const Text('Live-Tracking aktivieren'),
                  subtitle: const Text('Position in Echtzeit teilen (LiveTrack24)'),
                  value: provider.liveTrackingEnabled,
                  onChanged: (v) => provider.saveSettings(liveTracking: v),
                ),
              ),
              if (provider.liveTrackingEnabled) ...[
                const SizedBox(height: 8),
                _InputTile(
                  controller: _trackingKeyCtrl,
                  label: 'LiveTrack24 API-Key',
                  icon: Icons.key,
                  obscure: true,
                  onChanged: (v) => provider.saveSettings(trackingKey: v),
                ),
                const SizedBox(height: 8),
                _InputTile(
                  controller: _trackingServerCtrl,
                  label: 'Server URL',
                  icon: Icons.cloud,
                  onChanged: (v) => provider.saveSettings(trackingServer: v),
                ),
              ],
              const SizedBox(height: 20),

              // === LUFTRAUM ===
              _SectionHeader(title: 'Luftraum', icon: Icons.layers),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'OpenAIP API-Key',
                        style: TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Für aktuelle Luftraumdaten benötigst du einen kostenlosen '
                        'API-Key von openAIP.net',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('openAIP.net im Browser öffnen...'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.open_in_browser),
                        label: const Text('openAIP.net öffnen'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // === ÜBER DIE APP ===
              _SectionHeader(title: 'Über', icon: Icons.info),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.paragliding, size: 32, color: Colors.blue),
                          SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('XCTracker',
                                  style: TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.bold)),
                              Text('Version 1.0.0',
                                  style: TextStyle(color: Colors.white54)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'XCTracker ist eine Open-Source Paragliding-App mit GPS-Tracking, '
                        'Variometer, XC-Scoring (FAI/DHV), IGC-Import/-Export & KMZ-Export '
                        'sowie Live-Tracking.\n\n'
                        'Unterstützte externe Geräte: Skytraxx Ultrabip, BlueFlyVario, '
                        'Flytec/Flymaster (via Bluetooth LE / NMEA).',
                        style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DeviceSection extends StatelessWidget {
  final FlightProvider provider;
  const _DeviceSection({required this.provider});

  @override
  Widget build(BuildContext context) {
    final isConnected = provider.externalDeviceService.isConnected;
    final deviceName = provider.externalDeviceService.connectedDeviceName;

    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(
              isConnected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
              color: isConnected ? Colors.blue : Colors.grey,
            ),
            title: Text(isConnected
                ? deviceName ?? 'Verbunden'
                : 'Kein Gerät verbunden'),
            subtitle: Text(isConnected
                ? 'Externes GPS & Vario aktiv'
                : 'Ultrabip, BlueFlyVario, Skytraxx...'),
            trailing: ElevatedButton(
              onPressed: () async {
                if (isConnected) {
                  await provider.externalDeviceService.disconnect();
                  provider.setUseExternalDevice(false);
                } else {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DeviceScanScreen(provider: provider),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isConnected ? Colors.red.shade800 : Colors.blue.shade700,
              ),
              child: Text(isConnected ? 'Trennen' : 'Verbinden'),
            ),
          ),
          if (isConnected)
            SwitchListTile(
              title: const Text('Externes Gerät nutzen'),
              subtitle: const Text('GPS & Vario vom externen Gerät verwenden'),
              value: provider.useExternalDevice,
              onChanged: provider.setUseExternalDevice,
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.blue),
          const SizedBox(width: 8),
          Text(
            title.toUpperCase(),
            style: const TextStyle(
                color: Colors.blue,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5),
          ),
        ],
      ),
    );
  }
}

class _InputTile extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscure;
  final ValueChanged<String>? onChanged;

  const _InputTile({
    required this.controller,
    required this.label,
    required this.icon,
    this.obscure = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: TextField(
          controller: controller,
          obscureText: obscure,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon, size: 20),
            border: InputBorder.none,
            labelStyle: const TextStyle(color: Colors.white54),
          ),
        ),
      ),
    );
  }
}
