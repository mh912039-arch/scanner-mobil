import 'package:flutter/material.dart';

import '../../core/constants/obd_constants.dart';
import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import '../../domain/models/obd_device.dart';

/// Panel konfigurasi koneksi Wi-Fi (TCP Socket), Bluetooth Classic (SPP), dan Mode Demo.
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
    this.selectedProtocolCode = '0',
    this.onProtocolChanged,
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
  final String selectedProtocolCode;

  final ValueChanged<String>? onProtocolChanged;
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
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              visualDensity: VisualDensity.compact,
            ),
            segments: const [
              ButtonSegment<ObdTransportMode>(
                value: ObdTransportMode.wifi,
                icon: Icon(Icons.wifi, size: 16),
                label: Text(
                  'Wi-Fi',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                ),
              ),
              ButtonSegment<ObdTransportMode>(
                value: ObdTransportMode.bluetooth,
                icon: Icon(Icons.bluetooth, size: 16),
                label: Text(
                  'BT SPP',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                ),
              ),
              ButtonSegment<ObdTransportMode>(
                value: ObdTransportMode.demo,
                icon: Icon(Icons.science_outlined, size: 16),
                label: Text(
                  'Demo',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                ),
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
          switch (widget.mode) {
            ObdTransportMode.wifi => _buildWifiFields(isLocked),
            ObdTransportMode.bluetooth => _buildBluetoothFields(isLocked),
            ObdTransportMode.demo => _buildDemoInfo(),
          },
          if (widget.mode != ObdTransportMode.demo &&
              widget.onProtocolChanged != null) ...[
            const SizedBox(height: 10),
            _buildProtocolPresets(),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: isConnectedOrBusy
                ? FilledButton.icon(
                    onPressed: widget.onDisconnect,
                    icon: const Icon(Icons.link_off, size: 18),
                    label: Text(
                      widget.mode == ObdTransportMode.demo
                          ? 'Hentikan Mode Demo'
                          : 'Putuskan Koneksi',
                    ),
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
                    icon: Icon(
                      widget.mode == ObdTransportMode.demo
                          ? Icons.play_circle_outline
                          : Icons.cable,
                      size: 18,
                    ),
                    label: Text(
                      widget.mode == ObdTransportMode.demo
                          ? 'Mode Demo (Simulasi)'
                          : 'Hubungkan & Inisialisasi ELM327',
                    ),
                    style: widget.mode == ObdTransportMode.demo
                        ? FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                            foregroundColor: Colors.white,
                          )
                        : null,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildProtocolPresets() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Preset Protokol ECU (untuk Mobil Jepang Lama / CAN):',
          style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: ObdConstants.supportedProtocols.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, index) {
              final option = ObdConstants.supportedProtocols[index];
              final selected = option.code == widget.selectedProtocolCode;
              return ChoiceChip(
                label: Text(
                  option.shortLabel,
                  style: const TextStyle(fontSize: 11),
                ),
                selected: selected,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                onSelected: (_) => widget.onProtocolChanged?.call(option.code),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDemoInfo() {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF2D1E07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFB45309)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mode Demo (Simulasi ELM327 v1.5)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFFFDE68A),
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Menguji Dashboard, Terminal AT, Baca/Hapus DTC (P0133 & P0300), dan Logging CSV/JSON tanpa hardware ELM327.',
            style: TextStyle(
              fontSize: 11.5,
              color: Color(0xFFFCD34D),
              height: 1.35,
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
