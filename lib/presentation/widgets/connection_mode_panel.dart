import 'package:flutter/material.dart';

import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import '../../domain/models/obd_device.dart';

/// Panel konfigurasi koneksi Wi-Fi (TCP Socket) dan Bluetooth Classic (SPP).
class ConnectionModePanel extends StatefulWidget {
  const ConnectionModePanel({
    super.key,
    required this.mode,
    required this.connectionState,
    required this.wifiHost,
    required this.wifiPort,
    required this.bluetoothDevices,
    required this.selectedDevice,
    required this.isScanningBluetooth,
    required this.onModeChanged,
    required this.onWifiConfigChanged,
    required this.onSelectBluetoothDevice,
    required this.onLoadBondedDevices,
    required this.onToggleDiscovery,
    required this.onConnect,
    required this.onDisconnect,
  });

  final ObdTransportMode mode;
  final ObdConnectionState connectionState;
  final String wifiHost;
  final int wifiPort;
  final List<ObdDevice> bluetoothDevices;
  final ObdDevice? selectedDevice;
  final bool isScanningBluetooth;

  final ValueChanged<ObdTransportMode> onModeChanged;
  final void Function(String host, int port) onWifiConfigChanged;
  final ValueChanged<ObdDevice> onSelectBluetoothDevice;
  final VoidCallback onLoadBondedDevices;
  final VoidCallback onToggleDiscovery;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  @override
  State<ConnectionModePanel> createState() => _ConnectionModePanelState();
}

class _ConnectionModePanelState extends State<ConnectionModePanel> {
  late final TextEditingController _hostController;
  late final TextEditingController _portController;

  @override
  void initState() {
    super.initState();
    _hostController = TextEditingController(text: widget.wifiHost);
    _portController = TextEditingController(text: widget.wifiPort.toString());
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  void _syncWifiInputs() {
    final parsedPort = int.tryParse(_portController.text.trim()) ?? 0;
    widget.onWifiConfigChanged(_hostController.text.trim(), parsedPort);
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = widget.connectionState.isActiveConnection ||
        widget.connectionState == ObdConnectionState.connecting;
    final isConnectedOrBusy = widget.connectionState.isActiveConnection ||
        widget.connectionState == ObdConnectionState.connecting;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<ObdTransportMode>(
            segments: const [
              ButtonSegment<ObdTransportMode>(
                value: ObdTransportMode.wifi,
                icon: Icon(Icons.wifi, size: 18),
                label: Text('Wi-Fi (TCP)'),
              ),
              ButtonSegment<ObdTransportMode>(
                value: ObdTransportMode.bluetooth,
                icon: Icon(Icons.bluetooth, size: 18),
                label: Text('Bluetooth (SPP)'),
              ),
            ],
            selected: {widget.mode},
            onSelectionChanged: isLocked
                ? null
                : (selection) {
                    if (selection.isNotEmpty) {
                      widget.onModeChanged(selection.first);
                    }
                  },
          ),
          const SizedBox(height: 12),
          if (widget.mode == ObdTransportMode.wifi)
            _buildWifiFields(isLocked)
          else
            _buildBluetoothFields(isLocked),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: isConnectedOrBusy
                ? FilledButton.icon(
                    onPressed: widget.onDisconnect,
                    icon: const Icon(Icons.link_off, size: 18),
                    label: const Text('Putuskan Koneksi'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB91C1C),
                      foregroundColor: Colors.white,
                    ),
                  )
                : FilledButton.icon(
                    onPressed: () {
                      if (widget.mode == ObdTransportMode.wifi) {
                        _syncWifiInputs();
                      }
                      widget.onConnect();
                    },
                    icon: const Icon(Icons.cable, size: 18),
                    label: const Text('Hubungkan & Inisialisasi ELM327'),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildWifiFields(bool isLocked) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: _hostController,
            enabled: !isLocked,
            keyboardType: TextInputType.number,
            onChanged: (_) => _syncWifiInputs(),
            decoration: const InputDecoration(
              labelText: 'IP Adaptor ELM327',
              hintText: '192.168.0.10',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: TextField(
            controller: _portController,
            enabled: !isLocked,
            keyboardType: TextInputType.number,
            onChanged: (_) => _syncWifiInputs(),
            decoration: const InputDecoration(
              labelText: 'Port TCP',
              hintText: '35000',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBluetoothFields(bool isLocked) {
    final devices = widget.bluetoothDevices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isLocked ? null : widget.onLoadBondedDevices,
                icon: const Icon(Icons.devices, size: 16),
                label: const Text('Muat Paired'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isLocked ? null : widget.onToggleDiscovery,
                icon: widget.isScanningBluetooth
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bluetooth_searching, size: 16),
                label: Text(
                  widget.isScanningBluetooth ? 'Stop Scan' : 'Pindai Baru',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (devices.isEmpty)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF1E293B)),
            ),
            child: const Text(
              'Belum ada perangkat dimuat. Tekan "Muat Paired" untuk melihat perangkat ELM327/OBDII yang sudah dipasangkan.',
              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            ),
          )
        else
          DropdownButtonFormField<ObdDevice>(
            value: devices.contains(widget.selectedDevice)
                ? widget.selectedDevice
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Pilih Perangkat Bluetooth',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: devices.map((device) {
              final tag = device.looksLikeObdAdapter
                  ? 'OBD'
                  : (device.isBonded ? 'Paired' : 'Baru');
              return DropdownMenuItem<ObdDevice>(
                value: device,
                child: Text(
                  '${device.name} (${device.address}) [$tag]',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              );
            }).toList(),
            onChanged: isLocked
                ? null
                : (device) {
                    if (device != null) {
                      widget.onSelectBluetoothDevice(device);
                    }
                  },
          ),
      ],
    );
  }
}
