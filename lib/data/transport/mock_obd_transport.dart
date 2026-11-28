import 'dart:async';
import 'dart:math' as math;

import '../../core/errors/obd_exception.dart';
import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import 'obd_transport_base.dart';

/// Implementasi [ObdTransport] simulasi adaptor ELM327 v1.5 tanpa hardware asli.
/// Menghasilkan respons AT, data sensor Mode 01 dinamis (gelombang sinus),
/// serta kode DTC Mode 03 yang dapat dihapus lewat Mode 04.
class MockObdTransport extends BaseObdTransport {
  MockObdTransport({
    Duration? fixedResponseDelay,
    List<String> initialDtcs = const ['P0133', 'P0300'],
    double Function()? elapsedSecondsProvider,
  })  : _fixedResponseDelay = fixedResponseDelay,
        _initialDtcs = List<String>.unmodifiable(initialDtcs),
        _elapsedSecondsProvider = elapsedSecondsProvider;

  final Duration? _fixedResponseDelay;
  final List<String> _initialDtcs;
  final double Function()? _elapsedSecondsProvider;

  bool _connected = false;
  DateTime? _connectedAt;
  int _commandCounter = 0;

  bool _echoEnabled = true;
  bool _spacesEnabled = true;
  String _protocolDescription = 'AUTO, ISO 15765-4 (CAN 11/500)';
  final List<String> _activeDtcs = [];

  /// Daftar kode DTC simulasi yang sedang tersimpan di memori ECU virtual.
  List<String> get activeSimulatedDtcs => List<String>.unmodifiable(_activeDtcs);

  @override
  bool get isConnected => _connected && currentState.isActiveConnection;

  @override
  Future<void> connect(ObdConnectionConfig config) async {
    if (isDisposed) {
      throw const ObdConnectionException('MockObdTransport sudah di-dispose.');
    }
    if (config is! DemoConnectionConfig) {
      throw ArgumentError(
        'MockObdTransport memerlukan DemoConnectionConfig.',
      );
    }

    await disconnect();
    updateState(ObdConnectionState.connecting);

    await Future<void>.delayed(_fixedResponseDelay ?? const Duration(milliseconds: 60));
    if (isDisposed) return;

    _connected = true;
    _connectedAt = DateTime.now();
    _commandCounter = 0;
    _echoEnabled = true;
    _spacesEnabled = true;
    _protocolDescription = 'AUTO, ISO 15765-4 (CAN 11/500)';
    _activeDtcs
      ..clear()
      ..addAll(_initialDtcs);

    updateState(ObdConnectionState.connected);
  }

  @override
  Future<void> send(String command) async {
    if (!isConnected) {
      throw const ObdNotConnectedException('MockObdTransport belum terhubung.');
    }

    final normalized = command.replaceAll(RegExp(r'[\r\n]+'), '').trim().toUpperCase();
    final delay = _nextDelay();

    // Jalankan asinkron setelah jeda realistis 40-80ms seperti dongle ELM327 asli.
    unawaited(
      Future<void>.delayed(delay).then((_) {
        if (!isConnected || isDisposed) return;
        final response = _buildResponse(normalized);
        emitData(response);
      }),
    );
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    updateState(ObdConnectionState.disconnected);
  }

  Duration _nextDelay() {
    if (_fixedResponseDelay != null) return _fixedResponseDelay;
    // Variasi deterministik halus di rentang 40..80 ms.
    final ms = 40 + ((_commandCounter++ * 11) % 41);
    return Duration(milliseconds: ms);
  }

  double _elapsedSeconds() {
    if (_elapsedSecondsProvider != null) {
      return _elapsedSecondsProvider();
    }
    final start = _connectedAt;
    if (start == null) return 0;
    return DateTime.now().difference(start).inMilliseconds / 1000.0;
  }

  String _buildResponse(String cmd) {
    final prefix = _echoEnabled ? '$cmd\r' : '';

    // --- Perintah AT Inisialisasi & Diagnostik ---
    if (cmd == 'ATZ') {
      _echoEnabled = true;
      _spacesEnabled = true;
      return '$cmd\r\r\nELM327 v1.5\r\n\r\n>';
    }
    if (cmd == 'ATI') {
      return '${prefix}ELM327 v1.5\r\r>';
    }
    if (cmd == 'ATE0') {
      _echoEnabled = false;
      return 'ATE0\rOK\r\r>';
    }
    if (cmd == 'ATE1') {
      _echoEnabled = true;
      return '${prefix}OK\r\r>';
    }
    if (cmd == 'ATL0' || cmd == 'ATL1' || cmd == 'ATH0' || cmd == 'ATH1') {
      return '${prefix}OK\r\r>';
    }
    if (cmd == 'ATS0') {
      _spacesEnabled = false;
      return '${prefix}OK\r\r>';
    }
    if (cmd == 'ATS1') {
      _spacesEnabled = true;
      return '${prefix}OK\r\r>';
    }
    if (cmd.startsWith('ATSP')) {
      final code = cmd.substring(4);
      _protocolDescription = _protocolNameForCode(code);
      return '${prefix}OK\r\r>';
    }
    if (cmd == 'ATDP') {
      return '$prefix$_protocolDescription\r\r>';
    }
    if (cmd == 'ATRV') {
      final t = _elapsedSeconds();
      // Voltase pengisian alternator dinamis antara 13.6V hingga 14.1V.
      final voltage = 13.85 + 0.25 * math.sin(t * 0.6);
      return '$prefix${voltage.toStringAsFixed(1)}V\r\r>';
    }

    // --- Mode 01 PIDs ---
    final t = _elapsedSeconds();
    if (cmd == '0100') {
      return '$prefix${_formatBytes([0x41, 0x00, 0xBE, 0x1F, 0xB8, 0x10])}\r\r>';
    }
    if (cmd == '010C') {
      // Engine RPM: siklus halus 850 .. 4150 RPM -> raw = RPM * 4
      final rpm = 850.0 + 3300.0 * (0.5 + 0.5 * math.sin(t * 0.45));
      final raw = (rpm * 4.0).round().clamp(0, 65535);
      final a = (raw >> 8) & 0xFF;
      final b = raw & 0xFF;
      return '$prefix${_formatBytes([0x41, 0x0C, a, b])}\r\r>';
    }
    if (cmd == '010D') {
      // Vehicle Speed: 0 .. 94 km/h
      final speed = (94.0 * (0.5 + 0.5 * math.sin(t * 0.35 - 0.5)))
          .round()
          .clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x0D, speed])}\r\r>';
    }
    if (cmd == '0105') {
      // Coolant Temp: 85 .. 95 °C (A = temp + 40)
      final tempC = (90.0 + 5.0 * math.sin(t * 0.15)).round().clamp(-40, 215);
      return '$prefix${_formatBytes([0x41, 0x05, tempC + 40])}\r\r>';
    }
    if (cmd == '0104') {
      // Engine Load: 22 .. 82 %
      final loadPct = 22.0 + 60.0 * (0.5 + 0.5 * math.sin(t * 0.45 - 0.2));
      final a = ((loadPct * 255.0) / 100.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x04, a])}\r\r>';
    }
    if (cmd == '0111') {
      // Throttle Position: 14 .. 74 %
      final throttlePct = 14.0 + 60.0 * (0.5 + 0.5 * math.sin(t * 0.45));
      final a = ((throttlePct * 255.0) / 100.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x11, a])}\r\r>';
    }

    // --- Mode 03 Read DTC & Mode 04 Clear DTC ---
    if (cmd == '03') {
      if (_activeDtcs.isEmpty) {
        return '$prefix${_formatBytes([0x43, 0x00])}\r\r>';
      }
      final bytes = <int>[0x43, _activeDtcs.length];
      for (final dtc in _activeDtcs) {
        bytes.addAll(_encodeDtcToBytes(dtc));
      }
      return '$prefix${_formatBytes(bytes)}\r\r>';
    }
    if (cmd == '04') {
      _activeDtcs.clear();
      return '$prefix${_formatBytes([0x44])}\r\r>';
    }

    if (cmd.startsWith('AT')) {
      return '$prefix?\r\r>';
    }
    return '${prefix}NO DATA\r\r>';
  }

  String _formatBytes(List<int> bytes) {
    final hex = bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .toList();
    return _spacesEnabled ? hex.join(' ') : hex.join();
  }

  List<int> _encodeDtcToBytes(String rawCode) {
    final code = rawCode.trim().toUpperCase();
    if (code.length != 5) return [0x00, 0x00];

    final prefixBits = switch (code[0]) {
      'P' => 0,
      'C' => 1,
      'B' => 2,
      'U' => 3,
      _ => 0,
    };
    final d2 = int.tryParse(code[1], radix: 16) ?? 0;
    final d3 = int.tryParse(code[2], radix: 16) ?? 0;
    final d4 = int.tryParse(code[3], radix: 16) ?? 0;
    final d5 = int.tryParse(code[4], radix: 16) ?? 0;

    final b1 = (prefixBits << 6) | ((d2 & 0x03) << 4) | (d3 & 0x0F);
    final b2 = ((d4 & 0x0F) << 4) | (d5 & 0x0F);
    return [b1, b2];
  }

  String _protocolNameForCode(String code) {
    return switch (code) {
      '3' => 'ISO 9141-2',
      '4' => 'ISO 14230-4 (KWP 5BAUD)',
      '5' => 'ISO 14230-4 (KWP FAST)',
      '6' => 'ISO 15765-4 (CAN 11/500)',
      '7' => 'ISO 15765-4 (CAN 29/500)',
      '8' => 'ISO 15765-4 (CAN 11/250)',
      _ => 'AUTO, ISO 15765-4 (CAN 11/500)',
    };
  }
}
