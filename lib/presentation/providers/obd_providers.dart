import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/obd_constants.dart';
import '../../core/errors/obd_exception.dart';
import '../../core/permissions/bluetooth_permission_service.dart';
import '../../data/repositories/sqlite_dtc_repository.dart';
import '../../data/repositories/sqlite_logging_repository.dart';
import '../../data/repositories/sqlite_workshop_repository.dart';
import '../../data/transport/bluetooth_obd_transport.dart';
import '../../data/transport/mock_obd_transport.dart';
import '../../data/transport/wifi_obd_transport.dart';
import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import '../../domain/models/obd_device.dart';
import '../../domain/models/terminal_log_entry.dart';
import '../../domain/protocol/obd_command_queue.dart';
import '../../domain/protocol/obd_parser.dart';
import '../../domain/repositories/dtc_repository.dart';
import '../../domain/repositories/logging_repository.dart';
import '../../domain/repositories/workshop_repository.dart';
import '../../domain/services/pdf_report_service.dart';
import '../../domain/services/senior_mechanic_advisor.dart';
import '../../domain/services/session_export_service.dart';
import '../../domain/transport/obd_transport.dart';

class ObdTerminalState {
  const ObdTerminalState({
    this.mode = ObdTransportMode.wifi,
    this.connectionState = ObdConnectionState.disconnected,
    this.wifiHost = ObdConstants.defaultWifiHost,
    this.wifiPort = ObdConstants.defaultWifiPort,
    this.bluetoothDevices = const [],
    this.selectedDevice,
    this.isScanningBluetooth = false,
    this.isSendingCommand = false,
    this.logs = const [],
    this.lastError,
    this.hasSavedConfigForReconnect = false,
    this.permissionPermanentlyDenied = false,
    this.adapterVersion,
    this.isSuspectedCloneV21 = false,
    this.activeProtocolDescription,
    this.selectedProtocolCode = '0',
  });

  final ObdTransportMode mode;
  final ObdConnectionState connectionState;
  final String wifiHost;
  final int wifiPort;
  final List<ObdDevice> bluetoothDevices;
  final ObdDevice? selectedDevice;
  final bool isScanningBluetooth;
  final bool isSendingCommand;
  final List<TerminalLogEntry> logs;
  final String? lastError;
  final bool hasSavedConfigForReconnect;
  final bool permissionPermanentlyDenied;
  final String? adapterVersion;
  final bool isSuspectedCloneV21;
  final String? activeProtocolDescription;
  final String selectedProtocolCode;

  bool get isBusy =>
      connectionState == ObdConnectionState.connecting ||
      connectionState == ObdConnectionState.initializing;

  bool get isReadyForCommands =>
      connectionState == ObdConnectionState.initialized ||
      connectionState == ObdConnectionState.connected;

  bool get isDemoModeActive =>
      mode == ObdTransportMode.demo && connectionState.isActiveConnection;

  ObdTerminalState copyWith({
    ObdTransportMode? mode,
    ObdConnectionState? connectionState,
    String? wifiHost,
    int? wifiPort,
    List<ObdDevice>? bluetoothDevices,
    ObdDevice? selectedDevice,
    bool clearSelectedDevice = false,
    bool? isScanningBluetooth,
    bool? isSendingCommand,
    List<TerminalLogEntry>? logs,
    String? lastError,
    bool clearLastError = false,
    bool? hasSavedConfigForReconnect,
    bool? permissionPermanentlyDenied,
    String? adapterVersion,
    bool clearAdapterVersion = false,
    bool? isSuspectedCloneV21,
    String? activeProtocolDescription,
    bool clearProtocolDescription = false,
    String? selectedProtocolCode,
  }) {
    return ObdTerminalState(
      mode: mode ?? this.mode,
      connectionState: connectionState ?? this.connectionState,
      wifiHost: wifiHost ?? this.wifiHost,
      wifiPort: wifiPort ?? this.wifiPort,
      bluetoothDevices: bluetoothDevices ?? this.bluetoothDevices,
      selectedDevice:
          clearSelectedDevice ? null : (selectedDevice ?? this.selectedDevice),
      isScanningBluetooth: isScanningBluetooth ?? this.isScanningBluetooth,
      isSendingCommand: isSendingCommand ?? this.isSendingCommand,
      logs: logs ?? this.logs,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      hasSavedConfigForReconnect:
          hasSavedConfigForReconnect ?? this.hasSavedConfigForReconnect,
      permissionPermanentlyDenied:
          permissionPermanentlyDenied ?? this.permissionPermanentlyDenied,
      adapterVersion: clearAdapterVersion
          ? null
          : (adapterVersion ?? this.adapterVersion),
      isSuspectedCloneV21: isSuspectedCloneV21 ?? this.isSuspectedCloneV21,
      activeProtocolDescription: clearProtocolDescription
          ? null
          : (activeProtocolDescription ?? this.activeProtocolDescription),
      selectedProtocolCode: selectedProtocolCode ?? this.selectedProtocolCode,
    );
  }
}

final bluetoothPermissionServiceProvider =
    Provider<BluetoothPermissionService>(
  (ref) => const BluetoothPermissionService(),
);

final obdParserProvider = Provider<ObdParser>((ref) => const ObdParser());

final dtcRepositoryProvider = Provider<DtcRepository>(
  (ref) => SqliteDtcRepository(),
);

final loggingRepositoryProvider = Provider<LoggingRepository>(
  (ref) => SqliteLoggingRepository(),
);

final sessionExportServiceProvider = Provider<SessionExportService>(
  (ref) => const SessionExportService(),
);

final workshopRepositoryProvider = Provider<WorkshopRepository>(
  (ref) => SqliteWorkshopRepository(),
);

final pdfReportServiceProvider = Provider<PdfReportService>(
  (ref) => const PdfReportService(),
);

final seniorMechanicAdvisorProvider = Provider<SeniorMechanicAdvisor>(
  (ref) => const SeniorMechanicAdvisor(),
);

final wifiTransportProvider = Provider<WifiObdTransport>((ref) {
  final transport = WifiObdTransport();
  ref.onDispose(() => transport.dispose());
  return transport;
});

final bluetoothTransportProvider = Provider<BluetoothObdTransport>((ref) {
  final transport = BluetoothObdTransport(
    permissionService: ref.watch(bluetoothPermissionServiceProvider),
  );
  ref.onDispose(() => transport.dispose());
  return transport;
});

final mockTransportProvider = Provider<MockObdTransport>((ref) {
  final transport = MockObdTransport();
  ref.onDispose(() => transport.dispose());
  return transport;
});

final obdTerminalProvider =
    StateNotifierProvider<ObdTerminalNotifier, ObdTerminalState>((ref) {
  final notifier = ObdTerminalNotifier(
    wifiTransport: ref.watch(wifiTransportProvider),
    bluetoothTransport: ref.watch(bluetoothTransportProvider),
    mockTransport: ref.watch(mockTransportProvider),
    permissionService: ref.watch(bluetoothPermissionServiceProvider),
    parser: ref.watch(obdParserProvider),
  );
  ref.onDispose(() => notifier.disposeResources());
  return notifier;
});

class ObdTerminalNotifier extends StateNotifier<ObdTerminalState> {
  ObdTerminalNotifier({
    required WifiObdTransport wifiTransport,
    required BluetoothObdTransport bluetoothTransport,
    required MockObdTransport mockTransport,
    required BluetoothPermissionService permissionService,
    required ObdParser parser,
  })  : _wifiTransport = wifiTransport,
        _bluetoothTransport = bluetoothTransport,
        _mockTransport = mockTransport,
        _permissionService = permissionService,
        _parser = parser,
        super(const ObdTerminalState()) {
    _appendLog(
      TerminalLogDirection.system,
      'Sistem siap. Pilih Wi-Fi, Bluetooth, atau Mode Demo lalu hubungkan.',
    );
  }

  final WifiObdTransport _wifiTransport;
  final BluetoothObdTransport _bluetoothTransport;
  final MockObdTransport _mockTransport;
  final BluetoothPermissionService _permissionService;
  final ObdParser _parser;

  ObdTransport? _activeTransport;
  ObdCommandQueue? _activeQueue;
  ObdConnectionConfig? _lastConfig;

  StreamSubscription<ObdConnectionState>? _transportStateSub;
  StreamSubscription<ObdQueueLogEvent>? _queueLogSub;
  StreamSubscription<ObdDevice>? _discoverySub;

  static const int _maxLogEntries = 500;

  void setMode(ObdTransportMode mode) {
    if (state.mode == mode || state.connectionState.isActiveConnection) {
      return;
    }
    state = state.copyWith(
      mode: mode,
      clearLastError: true,
      permissionPermanentlyDenied: false,
    );
    final modeLabel = switch (mode) {
      ObdTransportMode.wifi => 'Wi-Fi (TCP Socket)',
      ObdTransportMode.bluetooth => 'Bluetooth Classic (SPP)',
      ObdTransportMode.demo => 'Mode Demo (Simulasi ELM327)',
    };
    _appendLog(
      TerminalLogDirection.system,
      'Mode koneksi diubah ke $modeLabel.',
    );
  }

  void updateWifiConfig({String? host, int? port}) {
    state = state.copyWith(
      wifiHost: host?.trim() ?? state.wifiHost,
      wifiPort: port ?? state.wifiPort,
      clearLastError: true,
    );
  }

  void selectBluetoothDevice(ObdDevice device) {
    state = state.copyWith(
      selectedDevice: device,
      clearLastError: true,
    );
  }

  Future<void> loadBondedBluetoothDevices() async {
    try {
      state = state.copyWith(
        clearLastError: true,
        permissionPermanentlyDenied: false,
      );
      final devices = await _bluetoothTransport.getBondedDevices();
      final currentSelected = state.selectedDevice;
      ObdDevice? nextSelected = currentSelected;
      if (nextSelected == null || !devices.contains(nextSelected)) {
        nextSelected = devices.isNotEmpty ? devices.first : null;
      }

      state = state.copyWith(
        bluetoothDevices: devices,
        selectedDevice: nextSelected,
      );

      _appendLog(
        TerminalLogDirection.system,
        devices.isEmpty
            ? 'Tidak ada perangkat Bluetooth paired. Gunakan "Pindai Baru" atau pair adaptor ELM327 di Pengaturan Android.'
            : 'Ditemukan ${devices.length} perangkat Bluetooth paired.',
      );
    } on ObdPermissionException catch (e) {
      state = state.copyWith(
        lastError: e.message,
        permissionPermanentlyDenied: e.isPermanentlyDenied,
      );
      _appendLog(TerminalLogDirection.error, e.message);
    } on ObdException catch (e) {
      state = state.copyWith(lastError: e.message);
      _appendLog(TerminalLogDirection.error, e.message);
    } catch (e) {
      final msg = 'Gagal memuat perangkat Bluetooth: $e';
      state = state.copyWith(lastError: msg);
      _appendLog(TerminalLogDirection.error, msg);
    }
  }

  Future<void> toggleBluetoothDiscovery() async {
    if (state.isScanningBluetooth) {
      await _stopBluetoothDiscovery();
      return;
    }

    try {
      state = state.copyWith(
        isScanningBluetooth: true,
        clearLastError: true,
        permissionPermanentlyDenied: false,
      );
      _appendLog(
        TerminalLogDirection.system,
        'Memulai pemindaian perangkat Bluetooth Classic...',
      );

      await _discoverySub?.cancel();
      _discoverySub = _bluetoothTransport.startDiscovery().listen(
        (device) {
          final existing = List<ObdDevice>.from(state.bluetoothDevices);
          final idx = existing.indexWhere((d) => d.address == device.address);
          if (idx >= 0) {
            existing[idx] = device;
          } else {
            existing.add(device);
          }
          state = state.copyWith(
            bluetoothDevices: existing,
            selectedDevice: state.selectedDevice ?? device,
          );
        },
        onError: (Object error) {
          state = state.copyWith(
            isScanningBluetooth: false,
            lastError: error.toString(),
          );
          _appendLog(
            TerminalLogDirection.error,
            'Pemindaian Bluetooth error: $error',
          );
        },
        onDone: () {
          state = state.copyWith(isScanningBluetooth: false);
          _appendLog(
            TerminalLogDirection.system,
            'Pemindaian Bluetooth selesai.',
          );
        },
      );
    } on ObdPermissionException catch (e) {
      state = state.copyWith(
        isScanningBluetooth: false,
        lastError: e.message,
        permissionPermanentlyDenied: e.isPermanentlyDenied,
      );
      _appendLog(TerminalLogDirection.error, e.message);
    } catch (e) {
      final msg = 'Gagal memulai discovery Bluetooth: $e';
      state = state.copyWith(isScanningBluetooth: false, lastError: msg);
      _appendLog(TerminalLogDirection.error, msg);
    }
  }

  Future<void> _stopBluetoothDiscovery() async {
    if (!state.isScanningBluetooth && _discoverySub == null) {
      return;
    }
    await _discoverySub?.cancel();
    _discoverySub = null;
    try {
      await _bluetoothTransport.cancelDiscovery();
    } catch (_) {
      // Abaikan jika plugin channel tidak tersedia (mis. saat unit test / non-Android).
    }
    if (mounted) {
      state = state.copyWith(isScanningBluetooth: false);
    }
  }

  Future<void> openAppPermissionSettings() async {
    await _permissionService.openSystemSettings();
  }

  /// Mengirim perintah melalui `ObdCommandQueue` yang aktif agar seluruh fitur
  /// (Terminal, Live Dashboard, Diagnosa DTC) berbagi satu antrean sekuensial.
  Future<String> enqueueCommand(
    String rawCommand, {
    Duration? timeout,
  }) async {
    final queue = _activeQueue;
    if (queue == null || !(_activeTransport?.isConnected ?? false)) {
      throw const ObdNotConnectedException();
    }
    return queue.enqueue(rawCommand, timeout: timeout);
  }

  /// Membuka koneksi sesuai mode aktif lalu menjalankan urutan inisialisasi `ATZ`–`ATSP0`.
  Future<void> connectAndInitialize() async {
    if (state.isBusy) return;

    final config = _buildConfigFromState();
    if (config == null) return;

    await _connectWithConfig(config);
  }

  /// Menghubungkan ulang memakai konfigurasi koneksi terakhir (FR-1 Quick Reconnect).
  Future<void> reconnect() async {
    final config = _lastConfig ?? _buildConfigFromState();
    if (config == null) return;
    await _connectWithConfig(config);
  }

  ObdConnectionConfig? _buildConfigFromState() {
    if (state.mode == ObdTransportMode.demo) {
      return const DemoConnectionConfig();
    }
    if (state.mode == ObdTransportMode.wifi) {
      if (state.wifiHost.trim().isEmpty) {
        const msg = 'IP host Wi-Fi tidak boleh kosong.';
        state = state.copyWith(lastError: msg);
        _appendLog(TerminalLogDirection.error, msg);
        return null;
      }
      if (state.wifiPort <= 0 || state.wifiPort > 65535) {
        const msg = 'Port TCP harus berada di rentang 1–65535.';
        state = state.copyWith(lastError: msg);
        _appendLog(TerminalLogDirection.error, msg);
        return null;
      }
      return WifiConnectionConfig(
        host: state.wifiHost.trim(),
        port: state.wifiPort,
      );
    }

    final device = state.selectedDevice;
    if (device == null) {
      const msg = 'Pilih perangkat Bluetooth ELM327 terlebih dahulu.';
      state = state.copyWith(lastError: msg);
      _appendLog(TerminalLogDirection.error, msg);
      return null;
    }
    return BluetoothConnectionConfig(
      address: device.address,
      deviceName: device.name,
    );
  }

  Future<void> _connectWithConfig(ObdConnectionConfig config) async {
    await _stopBluetoothDiscovery();
    await _teardownActiveSession(keepDisconnectedLog: false);

    _lastConfig = config;
    state = state.copyWith(
      connectionState: ObdConnectionState.connecting,
      clearLastError: true,
      hasSavedConfigForReconnect: true,
      permissionPermanentlyDenied: false,
      clearAdapterVersion: true,
      isSuspectedCloneV21: false,
      clearProtocolDescription: true,
    );

    final transport = switch (config) {
      WifiConnectionConfig() => _wifiTransport,
      BluetoothConnectionConfig() => _bluetoothTransport,
      DemoConnectionConfig() => _mockTransport,
    };

    _activeTransport = transport;
    final queue = ObdCommandQueue(transport);
    _activeQueue = queue;

    _transportStateSub = transport.connectionStateStream.listen((tState) {
      if (state.connectionState == ObdConnectionState.initializing &&
          tState == ObdConnectionState.connected) {
        return;
      }
      state = state.copyWith(connectionState: tState);
      if (tState == ObdConnectionState.disconnected) {
        _appendLog(
          TerminalLogDirection.system,
          'Koneksi transport terputus.',
        );
      }
    });

    _queueLogSub = queue.logEvents.listen((event) {
      switch (event.type) {
        case ObdQueueLogType.tx:
          _appendLog(TerminalLogDirection.tx, event.payload);
        case ObdQueueLogType.rx:
          _appendLog(TerminalLogDirection.rx, event.payload);
        case ObdQueueLogType.warning:
          _appendLog(TerminalLogDirection.error, event.payload);
      }
    });

    final targetLabel = switch (config) {
      WifiConnectionConfig() => 'Wi-Fi ${config.endpointLabel}',
      BluetoothConnectionConfig() => 'Bluetooth ${config.displayLabel}',
      DemoConnectionConfig() => 'Simulator ELM327 v1.5 (Mode Demo)',
    };

    _appendLog(TerminalLogDirection.system, 'Menghubungkan ke $targetLabel...');

    try {
      await transport.connect(config);
      state = state.copyWith(connectionState: ObdConnectionState.initializing);
      _appendLog(
        TerminalLogDirection.system,
        'Socket terhubung. Memulai inisialisasi ATZ -> ATSP0...',
      );

      final steps = await queue.initializeAdapter();
      final warnings = steps.where((s) => s.hasAdapterWarning).length;

      // Jika pengguna memilih protokol manual sebelumnya, terapkan ulang selain ATSP0.
      if (state.selectedProtocolCode != '0') {
        await queue.enqueue('ATSP${state.selectedProtocolCode}');
      }

      await _probeAdapterDiagnostics(queue);

      state = state.copyWith(
        connectionState: ObdConnectionState.initialized,
        clearLastError: true,
      );
      _appendLog(
        TerminalLogDirection.system,
        warnings == 0
            ? 'Inisialisasi ECU selesai (${steps.length} perintah AT). Adaptor siap.'
            : 'Inisialisasi selesai dengan $warnings peringatan adaptor (periksa log di atas).',
      );
    } on ObdPermissionException catch (e) {
      state = state.copyWith(
        connectionState: ObdConnectionState.error,
        lastError: e.message,
        permissionPermanentlyDenied: e.isPermanentlyDenied,
      );
      _appendLog(TerminalLogDirection.error, e.message);
      await _teardownActiveSession(keepDisconnectedLog: false);
    } on ObdException catch (e) {
      state = state.copyWith(
        connectionState: ObdConnectionState.error,
        lastError: e.message,
      );
      _appendLog(TerminalLogDirection.error, e.message);
      await _teardownActiveSession(keepDisconnectedLog: false);
    } catch (e) {
      final msg = 'Koneksi/inisialisasi gagal: $e';
      state = state.copyWith(
        connectionState: ObdConnectionState.error,
        lastError: msg,
      );
      _appendLog(TerminalLogDirection.error, msg);
      await _teardownActiveSession(keepDisconnectedLog: false);
    }
  }

  /// Memeriksa versi firmware (`ATI`) dan protokol aktif (`ATDP`) tanpa menggagalkan sesi.
  Future<void> _probeAdapterDiagnostics(ObdCommandQueue queue) async {
    try {
      final version = await queue.enqueue(ObdConstants.cmdAdapterVersion);
      final isV21 = _parser.isSuspectedCloneV21(version);
      final protocol = await queue.enqueue(ObdConstants.cmdDescribeProtocol);

      state = state.copyWith(
        adapterVersion: version,
        isSuspectedCloneV21: isV21,
        activeProtocolDescription: protocol,
      );

      if (isV21) {
        _appendLog(
          TerminalLogDirection.error,
          'Peringatan Diagnostik: Adaptor terdeteksi "$version". Versi v2.1 kloning sering gagal pada beberapa perintah AT/ECU. Disarankan memakai ELM327 v1.5 (PIC18F25K80).',
        );
      }
    } catch (_) {
      // Diagnostik tambahan bersifat opsional, jangan gagalkan koneksi utama.
    }
  }

  /// Mengubah protokol kendaraan manual (`ATSP0`..`ATSP8`) untuk mobil tua/non-CAN.
  Future<void> applyProtocol(String protocolCode) async {
    state = state.copyWith(selectedProtocolCode: protocolCode);
    if (!state.isReadyForCommands) return;

    try {
      await enqueueCommand('ATSP$protocolCode');
      final desc = await enqueueCommand(ObdConstants.cmdDescribeProtocol);
      state = state.copyWith(activeProtocolDescription: desc);
      _appendLog(
        TerminalLogDirection.system,
        'Protokol diubah ke ATSP$protocolCode ($desc).',
      );
    } on ObdException catch (e) {
      state = state.copyWith(lastError: e.message);
      _appendLog(TerminalLogDirection.error, e.message);
    }
  }

  Future<void> disconnect() async {
    await _teardownActiveSession(keepDisconnectedLog: true);
    state = state.copyWith(
      connectionState: ObdConnectionState.disconnected,
      clearLastError: true,
    );
  }

  Future<void> sendManualCommand(String rawCommand) async {
    final trimmed = rawCommand.trim();
    if (trimmed.isEmpty) return;

    if (!state.isReadyForCommands) {
      const msg = 'Tidak dapat mengirim perintah: adaptor belum terhubung.';
      state = state.copyWith(lastError: msg);
      _appendLog(TerminalLogDirection.error, msg);
      return;
    }

    state = state.copyWith(isSendingCommand: true, clearLastError: true);
    try {
      await enqueueCommand(trimmed);
    } on ObdException catch (e) {
      state = state.copyWith(lastError: e.message);
      _appendLog(TerminalLogDirection.error, e.message);
    } catch (e) {
      final msg = 'Gagal mengirim perintah "$trimmed": $e';
      state = state.copyWith(lastError: msg);
      _appendLog(TerminalLogDirection.error, msg);
    } finally {
      state = state.copyWith(isSendingCommand: false);
    }
  }

  Future<void> runInitSequenceManually() async {
    final queue = _activeQueue;
    if (queue == null || !(_activeTransport?.isConnected ?? false)) {
      const msg =
          'Hubungkan adaptor terlebih dahulu sebelum menjalankan ATZ–ATSP0.';
      state = state.copyWith(lastError: msg);
      _appendLog(TerminalLogDirection.error, msg);
      return;
    }

    state = state.copyWith(
      connectionState: ObdConnectionState.initializing,
      isSendingCommand: true,
      clearLastError: true,
    );
    try {
      await queue.initializeAdapter();
      await _probeAdapterDiagnostics(queue);
      state = state.copyWith(connectionState: ObdConnectionState.initialized);
      _appendLog(
        TerminalLogDirection.system,
        'Re-inisialisasi ATZ–ATSP0 berhasil.',
      );
    } on ObdException catch (e) {
      state = state.copyWith(
        connectionState: ObdConnectionState.error,
        lastError: e.message,
      );
      _appendLog(TerminalLogDirection.error, e.message);
    } finally {
      state = state.copyWith(isSendingCommand: false);
    }
  }

  void clearLogs() {
    state = state.copyWith(logs: const []);
  }

  void _appendLog(TerminalLogDirection direction, String message) {
    final updated = List<TerminalLogEntry>.from(state.logs)
      ..add(
        TerminalLogEntry(
          timestamp: DateTime.now(),
          direction: direction,
          message: message,
        ),
      );
    if (updated.length > _maxLogEntries) {
      updated.removeRange(0, updated.length - _maxLogEntries);
    }
    state = state.copyWith(logs: updated);
  }

  Future<void> _teardownActiveSession({
    required bool keepDisconnectedLog,
  }) async {
    await _queueLogSub?.cancel();
    _queueLogSub = null;
    await _transportStateSub?.cancel();
    _transportStateSub = null;

    await _activeQueue?.dispose();
    _activeQueue = null;

    final transport = _activeTransport;
    _activeTransport = null;
    if (transport != null) {
      await transport.disconnect();
      if (keepDisconnectedLog) {
        _appendLog(
          TerminalLogDirection.system,
          'Koneksi diputus oleh pengguna.',
        );
      }
    }
  }

  Future<void> disposeResources() async {
    await _stopBluetoothDiscovery();
    await _teardownActiveSession(keepDisconnectedLog: false);
  }
}
