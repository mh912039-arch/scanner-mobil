import 'dart:async';
import 'dart:math' as math;

import '../../core/errors/obd_exception.dart';
import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import 'obd_transport_base.dart';

/// Implementasi [ObdTransport] simulasi adaptor ELM327 v1.5 tanpa hardware asli.
/// Mendukung Mode 01 dasar + 7 PID mekanik, Mode 02 Freeze Frame, Mode 03/04/07/0A DTC,
/// I/M Readiness (`0101`), dan pembacaan VIN multi-frame (`0902`).
class MockObdTransport extends BaseObdTransport {
  MockObdTransport({
    Duration? fixedResponseDelay,
    List<String> initialDtcs = const ['P0133', 'P0300'],
    List<String> initialPendingDtcs = const ['P0420'],
    List<String> initialPermanentDtcs = const ['P0133'],
    String simulatedVin = 'MHKV1BA2JKK012345',
    double Function()? elapsedSecondsProvider,
  })  : _fixedResponseDelay = fixedResponseDelay,
        _initialDtcs = List<String>.unmodifiable(initialDtcs),
        _initialPendingDtcs = List<String>.unmodifiable(initialPendingDtcs),
        _initialPermanentDtcs = List<String>.unmodifiable(initialPermanentDtcs),
        _simulatedVin = simulatedVin,
        _elapsedSecondsProvider = elapsedSecondsProvider;

  final Duration? _fixedResponseDelay;
  final List<String> _initialDtcs;
  final List<String> _initialPendingDtcs;
  final List<String> _initialPermanentDtcs;
  final String _simulatedVin;
  final double Function()? _elapsedSecondsProvider;

  bool _connected = false;
  DateTime? _connectedAt;
  int _commandCounter = 0;

  bool _echoEnabled = true;
  bool _spacesEnabled = true;
  String _protocolDescription = 'AUTO, ISO 15765-4 (CAN 11/500)';

  final List<String> _activeDtcs = [];
  final List<String> _pendingDtcs = [];
  final List<String> _permanentDtcs = [];
  bool _freezeFrameAvailable = true;

  /// Daftar kode Stored DTC simulasi yang sedang tersimpan di memori ECU virtual.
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

    await Future<void>.delayed(
      _fixedResponseDelay ?? const Duration(milliseconds: 60),
    );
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
    _pendingDtcs
      ..clear()
      ..addAll(_initialPendingDtcs);
    _permanentDtcs
      ..clear()
      ..addAll(_initialPermanentDtcs);
    _freezeFrameAvailable = true;

    updateState(ObdConnectionState.connected);
  }

  @override
  Future<void> send(String command) async {
    if (!isConnected) {
      throw const ObdNotConnectedException('MockObdTransport belum terhubung.');
    }

    final normalized =
        command.replaceAll(RegExp(r'[\r\n]+'), '').trim().toUpperCase();
    final delay = _nextDelay();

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

    // --- AT Commands ---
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
      final voltage = 13.85 + 0.25 * math.sin(t * 0.6);
      return '$prefix${voltage.toStringAsFixed(1)}V\r\r>';
    }

    // --- Mode 01 PIDs ---
    final t = _elapsedSeconds();
    if (cmd == '0100') {
      return '$prefix${_formatBytes([0x41, 0x00, 0xBE, 0x3F, 0xB8, 0x10])}\r\r>';
    }
    if (cmd == '0101') {
      // I/M Readiness: MIL ON jika ada stored DTC, spark ignition, beberapa monitor siap + EVAP pending
      final milByte = _activeDtcs.isNotEmpty
          ? (0x80 | (_activeDtcs.length & 0x7F))
          : 0x00;
      return '$prefix${_formatBytes([0x41, 0x01, milByte, 0x07, 0x65, 0x04])}\r\r>';
    }
    if (cmd == '0104') {
      final loadPct = 22.0 + 60.0 * (0.5 + 0.5 * math.sin(t * 0.45 - 0.2));
      final a = ((loadPct * 255.0) / 100.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x04, a])}\r\r>';
    }
    if (cmd == '0105') {
      final tempC = (90.0 + 5.0 * math.sin(t * 0.15)).round().clamp(-40, 215);
      return '$prefix${_formatBytes([0x41, 0x05, tempC + 40])}\r\r>';
    }
    if (cmd == '0106') {
      // STFT Bank 1: -6.2% .. +7.8%
      final stftPct = 0.8 + 7.0 * math.sin(t * 0.9);
      final a = ((stftPct * 128.0 / 100.0) + 128.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x06, a])}\r\r>';
    }
    if (cmd == '0107') {
      // LTFT Bank 1: +1.5% .. +4.7%
      final ltftPct = 3.1 + 1.6 * math.sin(t * 0.25);
      final a = ((ltftPct * 128.0 / 100.0) + 128.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x07, a])}\r\r>';
    }
    if (cmd == '010B') {
      // MAP: 32 .. 98 kPa
      final mapKpa = (32.0 + 66.0 * (0.5 + 0.5 * math.sin(t * 0.45)))
          .round()
          .clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x0B, mapKpa])}\r\r>';
    }
    if (cmd == '010C') {
      final rpm = 850.0 + 3300.0 * (0.5 + 0.5 * math.sin(t * 0.45));
      final raw = (rpm * 4.0).round().clamp(0, 65535);
      return '$prefix${_formatBytes([0x41, 0x0C, (raw >> 8) & 0xFF, raw & 0xFF])}\r\r>';
    }
    if (cmd == '010D') {
      final speed = (94.0 * (0.5 + 0.5 * math.sin(t * 0.35 - 0.5)))
          .round()
          .clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x0D, speed])}\r\r>';
    }
    if (cmd == '010E') {
      // Timing Advance: 8° .. 32° BTDC
      final deg = 20.0 + 12.0 * math.sin(t * 0.5);
      final a = ((deg + 64.0) * 2.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x0E, a])}\r\r>';
    }
    if (cmd == '010F') {
      // Intake Air Temp: 34 .. 44 °C
      final iatC = (39.0 + 5.0 * math.sin(t * 0.18)).round().clamp(-40, 215);
      return '$prefix${_formatBytes([0x41, 0x0F, iatC + 40])}\r\r>';
    }
    if (cmd == '0110') {
      // MAF: 2.8 .. 32.5 g/s
      final maf = 2.8 + 29.7 * (0.5 + 0.5 * math.sin(t * 0.45));
      final raw = (maf * 100.0).round().clamp(0, 65535);
      return '$prefix${_formatBytes([0x41, 0x10, (raw >> 8) & 0xFF, raw & 0xFF])}\r\r>';
    }
    if (cmd == '0111') {
      final throttlePct = 14.0 + 60.0 * (0.5 + 0.5 * math.sin(t * 0.45));
      final a = ((throttlePct * 255.0) / 100.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x11, a])}\r\r>';
    }
    if (cmd == '0114') {
      // O2 Sensor Voltage B1S1: osilasi cepat rich/lean 0.10V .. 0.88V
      final o2v = 0.49 + 0.39 * math.sin(t * 2.2);
      final a = (o2v * 200.0).round().clamp(0, 255);
      return '$prefix${_formatBytes([0x41, 0x14, a, 0x80])}\r\r>';
    }

    // --- Mode 02 Freeze Frame ---
    if (cmd.startsWith('02')) {
      if (!_freezeFrameAvailable) {
        return '${prefix}NO DATA\r\r>';
      }
      if (cmd == '020200') {
        final trigger = _activeDtcs.isNotEmpty ? _activeDtcs.first : 'P0133';
        return '$prefix${_formatBytes([0x42, 0x02, 0x00, ..._encodeDtcToBytes(trigger)])}\r\r>';
      }
      if (cmd == '020C00') {
        // 2250 RPM -> 9000 -> 0x2328
        return '$prefix${_formatBytes([0x42, 0x0C, 0x00, 0x23, 0x28])}\r\r>';
      }
      if (cmd == '020D00') {
        // 60 km/h
        return '$prefix${_formatBytes([0x42, 0x0D, 0x00, 0x3C])}\r\r>';
      }
      if (cmd == '020500') {
        // 92 °C -> 132 = 0x84
        return '$prefix${_formatBytes([0x42, 0x05, 0x00, 0x84])}\r\r>';
      }
      if (cmd == '020400') {
        // ~47.1% load -> 120 = 0x78
        return '$prefix${_formatBytes([0x42, 0x04, 0x00, 0x78])}\r\r>';
      }
      return '${prefix}NO DATA\r\r>';
    }

    // --- Mode 03 (Stored), 07 (Pending), 0A (Permanent), 04 (Clear) ---
    if (cmd == '03') {
      return '$prefix${_buildDtcPayload(0x43, _activeDtcs)}\r\r>';
    }
    if (cmd == '07') {
      return '$prefix${_buildDtcPayload(0x47, _pendingDtcs)}\r\r>';
    }
    if (cmd == '0A') {
      return '$prefix${_buildDtcPayload(0x4A, _permanentDtcs)}\r\r>';
    }
    if (cmd == '04') {
      _activeDtcs.clear();
      _pendingDtcs.clear();
      _freezeFrameAvailable = false;
      // Mode 0A (Permanent DTC) secara realistis tetap bertahan hingga drive cycle ECU lulus.
      return '$prefix${_formatBytes([0x44])}\r\r>';
    }

    // --- Mode 0902 (VIN Multi-Frame ISO-TP) ---
    if (cmd == '0902') {
      return '$prefix${_buildMultiFrameVinResponse(_simulatedVin)}\r\r>';
    }

    if (cmd.startsWith('AT')) {
      return '$prefix?\r\r>';
    }
    return '${prefix}NO DATA\r\r>';
  }

  String _buildDtcPayload(int serviceByte, List<String> codes) {
    if (codes.isEmpty) {
      return _formatBytes([serviceByte, 0x00]);
    }
    final bytes = <int>[serviceByte, codes.length];
    for (final code in codes) {
      bytes.addAll(_encodeDtcToBytes(code));
    }
    return _formatBytes(bytes);
  }

  String _buildMultiFrameVinResponse(String vin) {
    final payloadBytes = <int>[
      0x49,
      0x02,
      0x01,
      ...vin.codeUnits,
    ];
    final hexLen = payloadBytes.length.toRadixString(16).padLeft(3, '0').toUpperCase();
    final lines = <String>[hexLen];

    var offset = 0;
    var frameIndex = 0;
    while (offset < payloadBytes.length) {
      final chunkSize = frameIndex == 0 ? 6 : 7;
      final end = math.min(offset + chunkSize, payloadBytes.length);
      final slice = payloadBytes.sublist(offset, end);
      lines.add('$frameIndex:${_formatBytes(slice)}');
      offset = end;
      frameIndex++;
    }

    return lines.join('\r\n');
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
