import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/obd_constants.dart';
import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import '../providers/app_update_provider.dart';
import '../providers/obd_providers.dart';
import '../widgets/connection_mode_panel.dart';
import '../widgets/connection_status_banner.dart';
import '../widgets/terminal_console_view.dart';
import '../widgets/workshop_report_sheet.dart';

/// Halaman Koneksi, Diagnostik Adaptor (`ATI` / `ATSP`), dan Debug Terminal.
class DebugTerminalPage extends ConsumerStatefulWidget {
  const DebugTerminalPage({super.key});

  @override
  ConsumerState<DebugTerminalPage> createState() => _DebugTerminalPageState();
}

class _DebugTerminalPageState extends ConsumerState<DebugTerminalPage> {
  final TextEditingController _commandController = TextEditingController();
  bool _showConnectionPanel = true;
  bool _isConsoleMaximized = false;

  @override
  void dispose() {
    _commandController.dispose();
    super.dispose();
  }

  void _submitCommand() {
    final cmd = _commandController.text.trim();
    if (cmd.isEmpty) return;
    _commandController.clear();
    if (_showConnectionPanel) {
      setState(() => _showConnectionPanel = false);
    }
    ref.read(obdTerminalProvider.notifier).sendManualCommand(cmd);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(obdTerminalProvider);
    final notifier = ref.read(obdTerminalProvider.notifier);

    // Otomatis ciutkan panel koneksi saat sudah terhubung agar Log Respons ECU lega terlihat.
    ref.listen<ObdConnectionState>(
      obdTerminalProvider.select((s) => s.connectionState),
      (previous, next) {
        if (next == ObdConnectionState.initialized &&
            previous != ObdConnectionState.initialized &&
            mounted) {
          setState(() => _showConnectionPanel = false);
        }
      },
    );

    final modeLabel = switch (state.mode) {
      ObdTransportMode.wifi => 'Wi-Fi (${state.wifiHost}:${state.wifiPort})',
      ObdTransportMode.bluetooth =>
        state.selectedDevice?.name ?? 'Bluetooth SPP',
      ObdTransportMode.demo => 'Mode Demo (Simulasi)',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Koneksi & Terminal'),
        actions: [
          IconButton(
            tooltip: 'Cek Update Aplikasi',
            onPressed: () => _openAppUpdateDialog(context, ref),
            icon: const Icon(Icons.system_update_outlined),
          ),
          IconButton(
            tooltip: 'Profil Bengkel',
            onPressed: () => showWorkshopProfileDialog(context, ref),
            icon: const Icon(Icons.storefront_outlined),
          ),
          IconButton(
            tooltip: 'Pengaturan Protokol ECU',
            onPressed: () => _openProtocolDialog(context, state, notifier),
            icon: const Icon(Icons.tune),
          ),
          if (state.isReadyForCommands)
            TextButton.icon(
              onPressed: state.isSendingCommand
                  ? null
                  : notifier.runInitSequenceManually,
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('Re-Init'),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_isConsoleMaximized) ...[
                ConnectionStatusBanner(
                  connectionState: state.connectionState,
                  lastError: state.lastError,
                  canReconnect: state.hasSavedConfigForReconnect,
                  permissionPermanentlyDenied:
                      state.permissionPermanentlyDenied,
                  isDemoMode: state.isDemoModeActive,
                  onReconnect: notifier.reconnect,
                  onOpenSettings: notifier.openAppPermissionSettings,
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(
                    () => _showConnectionPanel = !_showConnectionPanel,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111827),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF1F2937)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.settings_input_hdmi,
                          size: 16,
                          color: Color(0xFF38BDF8),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Koneksi: $modeLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                        if (state.connectionState.isActiveConnection &&
                            !_showConnectionPanel)
                          TextButton(
                            onPressed: notifier.disconnect,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFF87171),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Putuskan',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        const SizedBox(width: 4),
                        Icon(
                          _showConnectionPanel
                              ? Icons.expand_less
                              : Icons.expand_more,
                          size: 20,
                          color: const Color(0xFF94A3B8),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showConnectionPanel) ...[
                  const SizedBox(height: 8),
                  ConnectionModePanel(
                    mode: state.mode,
                    connectionState: state.connectionState,
                    wifiHost: state.wifiHost,
                    wifiPort: state.wifiPort,
                    bluetoothDevices: state.bluetoothDevices,
                    selectedDevice: state.selectedDevice,
                    isScanningBluetooth: state.isScanningBluetooth,
                    selectedProtocolCode: state.selectedProtocolCode,
                    onProtocolChanged: notifier.applyProtocol,
                    onModeChanged: notifier.setMode,
                    onWifiConfigChanged: (host, port) =>
                        notifier.updateWifiConfig(host: host, port: port),
                    onSelectBluetoothDevice: notifier.selectBluetoothDevice,
                    onLoadBondedDevices: notifier.loadBondedBluetoothDevices,
                    onToggleDiscovery: notifier.toggleBluetoothDiscovery,
                    onConnect: notifier.connectAndInitialize,
                    onDisconnect: notifier.disconnect,
                  ),
                ],
                if (state.adapterVersion != null && !_showConnectionPanel) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: state.isSuspectedCloneV21
                          ? const Color(0xFF2D1E07)
                          : const Color(0xFF111827),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: state.isSuspectedCloneV21
                            ? const Color(0xFFD97706)
                            : const Color(0xFF1F2937),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          state.isSuspectedCloneV21
                              ? Icons.warning_amber_rounded
                              : Icons.memory,
                          size: 15,
                          color: state.isSuspectedCloneV21
                              ? const Color(0xFFFBBF24)
                              : const Color(0xFF38BDF8),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Firmware: ${state.adapterVersion} • Protokol: ${state.activeProtocolDescription ?? 'ATSP${state.selectedProtocolCode}'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
              ],
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: ObdConstants.quickDebugCommands.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final quick = ObdConstants.quickDebugCommands[index];
                    return ActionChip(
                      label: Text('${quick.command} · ${quick.label}'),
                      onPressed: state.isReadyForCommands
                          ? () {
                              if (_showConnectionPanel) {
                                setState(() => _showConnectionPanel = false);
                              }
                              notifier.sendManualCommand(quick.command);
                            }
                          : null,
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: TerminalConsoleView(
                  logs: state.logs,
                  onClearLogs: notifier.clearLogs,
                  isMaximized: _isConsoleMaximized,
                  onToggleMaximize: () => setState(
                    () => _isConsoleMaximized = !_isConsoleMaximized,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commandController,
                      enabled: state.isReadyForCommands,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      onSubmitted: (_) => _submitCommand(),
                      decoration: const InputDecoration(
                        hintText: 'Kirim perintah AT / PID (mis. ATI, ATRV, 010C)',
                        isDense: true,
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.keyboard_arrow_right),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 46,
                    child: FilledButton.icon(
                      onPressed:
                          state.isReadyForCommands ? _submitCommand : null,
                      icon: const Icon(Icons.send, size: 18),
                      label: const Text('Kirim'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openProtocolDialog(
    BuildContext context,
    ObdTerminalState state,
    ObdTerminalNotifier notifier,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Pemilihan Protokol ECU'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: ObdConstants.supportedProtocols.length,
              itemBuilder: (_, index) {
                final option = ObdConstants.supportedProtocols[index];
                final selected = option.code == state.selectedProtocolCode;
                return ListTile(
                  dense: true,
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: selected
                        ? const Color(0xFF38BDF8)
                        : const Color(0xFF64748B),
                  ),
                  title: Text(option.label),
                  selected: selected,
                  onTap: () {
                    notifier.applyProtocol(option.code);
                    Navigator.of(dialogContext).pop();
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  void _openAppUpdateDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Consumer(
          builder: (_, innerRef, __) {
            final updateState = innerRef.watch(appUpdateProvider);
            final updateNotifier = innerRef.read(appUpdateProvider.notifier);
            final info = updateState.availableUpdate;

            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.system_update, color: Color(0xFF38BDF8)),
                  SizedBox(width: 8),
                  Text('Pembaruan Aplikasi'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Versi terpasang: ${updateState.currentVersion.isEmpty ? '-' : 'v${updateState.currentVersion}'}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  if (updateState.isChecking)
                    const Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('Memeriksa rilis terbaru di GitHub...'),
                      ],
                    )
                  else if (info != null) ...[
                    Text(
                      'Versi baru tersedia: v${info.latestVersion} ${info.formattedSizeMb.isNotEmpty ? '(${info.formattedSizeMb})' : ''}',
                      style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (info.releaseNotes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 120),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B1120),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            info.releaseNotes,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ] else if (updateState.statusMessage != null)
                    Text(
                      updateState.statusMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFFCBD5E1),
                      ),
                    ),
                  if (updateState.isDownloading) ...[
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: updateState.downloadProgress > 0
                          ? updateState.downloadProgress
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Mengunduh APK... ${(updateState.downloadProgress * 100).round()}%',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                  if (updateState.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      updateState.errorMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFF87171),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: updateState.isDownloading
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tutup'),
                ),
                if (info == null)
                  FilledButton(
                    onPressed: updateState.isChecking
                        ? null
                        : () => updateNotifier.checkForUpdates(
                              silentOnError: false,
                            ),
                    child: const Text('Cek Sekarang'),
                  )
                else
                  FilledButton.icon(
                    onPressed: updateState.isDownloading
                        ? null
                        : updateNotifier.downloadAndInstall,
                    icon: const Icon(Icons.download, size: 17),
                    label: const Text('Unduh & Pasang'),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
