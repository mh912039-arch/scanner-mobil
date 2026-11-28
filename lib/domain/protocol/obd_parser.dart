import '../../core/errors/obd_exception.dart';
import '../models/im_readiness_status.dart';

/// Parser murni untuk respons mentah ELM327
/// (Mode 01 dasar + mekanik, Mode 02 Freeze Frame, Mode 03/07/0A DTC, Mode 04, Mode 09 VIN, ATRV, ATI).
class ObdParser {
  const ObdParser();

  static const List<String> _dtcPrefixMap = ['P', 'C', 'B', 'U'];

  static final RegExp _nonHexRegExp = RegExp(r'[^0-9A-F]');
  static final RegExp _canFramePrefixRegExp = RegExp(r'^[0-9A-F]+:');
  static final RegExp _canLengthLineRegExp = RegExp(r'^[0-9A-F]{3}$');
  static final RegExp _voltageRegExp = RegExp(r'(\d+(?:\.\d+)?)\s*V?');

  /// Mengecek apakah respons menandakan adaptor ELM327 v2.1 kloning yang berisiko bermasalah.
  bool isSuspectedCloneV21(String atiResponse) {
    final upper = atiResponse.toUpperCase();
    return upper.contains('ELM327') && upper.contains('V2.1');
  }

  // --- Mode 01 Dasar ---

  /// Mengurai RPM mesin dari respons PID `010C`: `((A * 256) + B) / 4`.
  double? parseRpm(String rawResponse) {
    final bytes = extractMode01Bytes('0C', rawResponse);
    if (bytes == null || bytes.length < 2) return null;
    return ((bytes[0] * 256) + bytes[1]) / 4.0;
  }

  /// Mengurai kecepatan kendaraan (km/h) dari respons PID `010D`: `A`.
  int? parseSpeedKmh(String rawResponse) {
    final bytes = extractMode01Bytes('0D', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes[0];
  }

  /// Mengurai suhu cairan pendingin mesin (°C) dari respons PID `0105`: `A - 40`.
  int? parseCoolantTempC(String rawResponse) {
    final bytes = extractMode01Bytes('05', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes[0] - 40;
  }

  /// Mengurai beban mesin (%) dari respons PID `0104`: `(A * 100) / 255`.
  double? parseEngineLoadPercent(String rawResponse) {
    final bytes = extractMode01Bytes('04', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return (bytes[0] * 100.0) / 255.0;
  }

  /// Mengurai posisi bukaan throttle (%) dari respons PID `0111`: `(A * 100) / 255`.
  double? parseThrottlePositionPercent(String rawResponse) {
    final bytes = extractMode01Bytes('11', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return (bytes[0] * 100.0) / 255.0;
  }

  /// Mengurai pembacaan voltase aki langsung dari perintah `ATRV` (mis. `12.6V`).
  double? parseBatteryVoltage(String rawResponse) {
    final upper = rawResponse.toUpperCase();
    if (_isAdapterErrorResponse(upper)) return null;

    final match = _voltageRegExp.firstMatch(upper);
    if (match == null) return null;
    return double.tryParse(match.group(1)!);
  }

  // --- Mode 01 Parameter Mekanik Pro ---

  /// Short Term Fuel Trim Bank 1 (`0106`): `((A - 128) * 100) / 128` (%).
  double? parseStftPercent(String rawResponse) {
    final bytes = extractMode01Bytes('06', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return ((bytes[0] - 128) * 100.0) / 128.0;
  }

  /// Long Term Fuel Trim Bank 1 (`0107`): `((A - 128) * 100) / 128` (%).
  double? parseLtftPercent(String rawResponse) {
    final bytes = extractMode01Bytes('07', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return ((bytes[0] - 128) * 100.0) / 128.0;
  }

  /// Intake Manifold Absolute Pressure / MAP (`010B`): `A` (kPa).
  int? parseMapKpa(String rawResponse) {
    final bytes = extractMode01Bytes('0B', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes[0];
  }

  /// Timing Advance (`010E`): `(A / 2) - 64` (derajat BTDC).
  double? parseTimingAdvanceDeg(String rawResponse) {
    final bytes = extractMode01Bytes('0E', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return (bytes[0] / 2.0) - 64.0;
  }

  /// Intake Air Temperature / IAT (`010F`): `A - 40` (°C).
  int? parseIntakeAirTempC(String rawResponse) {
    final bytes = extractMode01Bytes('0F', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes[0] - 40;
  }

  /// Mass Air Flow / MAF (`0110`): `((A * 256) + B) / 100` (g/s).
  double? parseMafGramsPerSec(String rawResponse) {
    final bytes = extractMode01Bytes('10', rawResponse);
    if (bytes == null || bytes.length < 2) return null;
    return ((bytes[0] * 256) + bytes[1]) / 100.0;
  }

  /// Oxygen Sensor B1S1 Voltage (`0114`): `A / 200` (Volt).
  double? parseO2VoltageB1S1(String rawResponse) {
    final bytes = extractMode01Bytes('14', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes[0] / 200.0;
  }

  /// I/M Readiness Status & MIL (`0101`).
  ImReadinessStatus? parseImReadiness(String rawResponse) {
    final bytes = extractMode01Bytes('01', rawResponse);
    if (bytes == null || bytes.length < 4) return null;

    final a = bytes[0];
    final b = bytes[1];
    final c = bytes[2];
    final d = bytes[3];

    final milOn = (a & 0x80) != 0;
    final dtcCount = a & 0x7F;
    final isDiesel = (b & 0x08) != 0;

    final monitors = <ReadinessMonitorItem>[
      ReadinessMonitorItem(
        name: 'Misfire',
        supported: (b & 0x01) != 0,
        completed: (b & 0x10) == 0,
      ),
      ReadinessMonitorItem(
        name: 'Sistem Bahan Bakar',
        supported: (b & 0x02) != 0,
        completed: (b & 0x20) == 0,
      ),
      ReadinessMonitorItem(
        name: 'Komponen Mesin',
        supported: (b & 0x04) != 0,
        completed: (b & 0x40) == 0,
      ),
    ];

    final nonContinuousBits = isDiesel
        ? const <(int, String)>[
            (0, 'NMHC Catalyst'),
            (1, 'NOx / SCR Monitor'),
            (3, 'Boost Pressure'),
            (5, 'Sensor Gas Buang'),
            (6, 'PM Filter (DPF)'),
            (7, 'Sistem EGR / VVT'),
          ]
        : const <(int, String)>[
            (0, 'Catalytic Converter'),
            (1, 'Heated Catalyst'),
            (2, 'Sistem EVAP'),
            (3, 'Secondary Air'),
            (5, 'Sensor Oksigen (O2)'),
            (6, 'Pemanas Sensor O2'),
            (7, 'Sistem EGR / VVT'),
          ];

    for (final (bit, label) in nonContinuousBits) {
      final mask = 1 << bit;
      monitors.add(
        ReadinessMonitorItem(
          name: label,
          supported: (c & mask) != 0,
          completed: (d & mask) == 0,
        ),
      );
    }

    return ImReadinessStatus(
      milOn: milOn,
      dtcCount: dtcCount,
      isDiesel: isDiesel,
      monitors: monitors,
    );
  }

  // --- Mode 02 Freeze Frame ---

  String? parseFreezeFrameDtc(String rawResponse) {
    final bytes = extractMode02Bytes('02', rawResponse);
    if (bytes == null || bytes.length < 2) return null;
    if (bytes[0] == 0 && bytes[1] == 0) return null;
    return decodeDtcPair(bytes[0], bytes[1]);
  }

  double? parseFreezeFrameRpm(String rawResponse) {
    final bytes = extractMode02Bytes('0C', rawResponse);
    if (bytes == null || bytes.length < 2) return null;
    return ((bytes[0] * 256) + bytes[1]) / 4.0;
  }

  int? parseFreezeFrameSpeed(String rawResponse) {
    final bytes = extractMode02Bytes('0D', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes[0];
  }

  int? parseFreezeFrameCoolant(String rawResponse) {
    final bytes = extractMode02Bytes('05', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return bytes[0] - 40;
  }

  double? parseFreezeFrameLoad(String rawResponse) {
    final bytes = extractMode02Bytes('04', rawResponse);
    if (bytes == null || bytes.isEmpty) return null;
    return (bytes[0] * 100.0) / 255.0;
  }

  List<int>? extractMode01Bytes(String pidByteHex, String rawResponse) {
    return _extractServiceBytes('41${pidByteHex.toUpperCase()}', rawResponse);
  }

  List<int>? extractMode02Bytes(String pidByteHex, String rawResponse) {
    final pid = pidByteHex.toUpperCase();
    // Utamakan format standar 42 <PID> 00 <DATA> (frame 0), lalu fallback ke 42 <PID> <DATA>.
    return _extractServiceBytes('42${pid}00', rawResponse) ??
        _extractServiceBytes('42$pid', rawResponse);
  }

  List<int>? _extractServiceBytes(String targetHeader, String rawResponse) {
    final upper = rawResponse.toUpperCase();
    if (_isAdapterErrorResponse(upper) || upper.contains('NO DATA')) {
      return null;
    }

    final lines = upper.split(RegExp(r'[\r\n]+'));

    for (final rawLine in lines) {
      final cleanLine = rawLine.replaceAll(_nonHexRegExp, '');
      final headerIndex = cleanLine.indexOf(targetHeader);
      if (headerIndex == -1) continue;

      final payloadHex = cleanLine.substring(headerIndex + targetHeader.length);
      if (payloadHex.length < 2) continue;

      final bytes = _hexStringToBytes(payloadHex);
      if (bytes.isNotEmpty) {
        return bytes;
      }
    }

    return null;
  }

  // --- Mode 03 (Stored), 07 (Pending), 0A (Permanent) DTC ---

  /// Mengurai respons Mode `03` (Stored), `07` (Pending), atau `0A` (Permanent)
  /// baik single-frame maupun multi-frame CAN serta ISO 9141-2 / KWP2000.
  List<String> parseDtcResponse(
    String rawResponse, {
    String serviceHeader = '43',
  }) {
    final upper = rawResponse.trim().toUpperCase();
    if (upper.isEmpty || upper.contains('NO DATA')) {
      return const [];
    }

    if (_isAdapterErrorResponse(upper)) {
      throw ObdProtocolException(
        'ECU tidak merespons permintaan baca DTC ($upper). Pastikan kunci kontak ON.',
      );
    }

    final normalizedHeader = serviceHeader.toUpperCase();
    final requestByte = switch (normalizedHeader) {
      '47' => '07',
      '4A' => '0A',
      _ => '03',
    };

    final lines = upper
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('SEARCHING'))
        .toList();

    final hasIsoTpFrames = lines.any((l) => _canFramePrefixRegExp.hasMatch(l));
    final result = <String>[];

    if (hasIsoTpFrames) {
      final combinedBuffer = StringBuffer();
      for (final line in lines) {
        if (_canLengthLineRegExp.hasMatch(line)) {
          continue;
        }
        final withoutPrefix = line.replaceFirst(_canFramePrefixRegExp, '');
        final hexOnly = withoutPrefix.replaceAll(_nonHexRegExp, '');
        combinedBuffer.write(hexOnly);
      }
      _decodeHexDtcPayload(
        combinedBuffer.toString(),
        serviceHeader: normalizedHeader,
        forceCanCountByte: true,
        out: result,
      );
    } else {
      for (final line in lines) {
        final hexOnly = line.replaceAll(_nonHexRegExp, '');
        if (hexOnly == requestByte || !hexOnly.contains(normalizedHeader)) {
          continue;
        }
        _decodeHexDtcPayload(
          hexOnly,
          serviceHeader: normalizedHeader,
          forceCanCountByte: false,
          out: result,
        );
      }
    }

    return result.toSet().toList();
  }

  List<String> parsePendingDtcResponse(String rawResponse) =>
      parseDtcResponse(rawResponse, serviceHeader: '47');

  List<String> parsePermanentDtcResponse(String rawResponse) =>
      parseDtcResponse(rawResponse, serviceHeader: '4A');

  /// Memastikan Mode `04` (Clear DTC) diterima oleh ECU (`44` atau `OK`).
  bool isClearDtcSuccess(String rawResponse) {
    final upper = rawResponse.toUpperCase();
    if (_isAdapterErrorResponse(upper)) return false;
    final cleanHex = upper.replaceAll(_nonHexRegExp, '');
    return cleanHex.contains('44') || upper.contains('OK');
  }

  /// Mengurai Vehicle Identification Number (VIN) 17 karakter dari Mode `0902`.
  String? parseVinResponse(String rawResponse) {
    final upper = rawResponse.trim().toUpperCase();
    if (upper.isEmpty ||
        upper.contains('NO DATA') ||
        _isAdapterErrorResponse(upper)) {
      return null;
    }

    final lines = upper
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('SEARCHING'))
        .toList();

    final combined = StringBuffer();
    for (final line in lines) {
      if (_canLengthLineRegExp.hasMatch(line)) {
        continue;
      }
      final withoutPrefix = line.replaceFirst(_canFramePrefixRegExp, '');
      final hexOnly = withoutPrefix.replaceAll(_nonHexRegExp, '');
      if (hexOnly == '0902') continue;
      combined.write(hexOnly);
    }

    final hexStream = combined.toString();
    final idx4902 = hexStream.indexOf('4902');
    if (idx4902 == -1) return null;

    final bytes = _hexStringToBytes(hexStream.substring(idx4902 + 4));
    if (bytes.isEmpty) return null;

    // Byte pertama setelah 49 02 biasanya jumlah item data (0x01) atau frame index.
    var startIndex = 0;
    if (bytes.length > 1 && bytes[0] <= 0x09) {
      startIndex = 1;
    }

    final vinBuffer = StringBuffer();
    for (var i = startIndex; i < bytes.length; i++) {
      final b = bytes[i];
      if (b == 0x00) continue;
      final isUpperAlphaNum =
          (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A);
      if (isUpperAlphaNum) {
        vinBuffer.writeCharCode(b);
      }
    }

    final vin = vinBuffer.toString();
    return vin.length >= 6 ? vin : null;
  }

  void _decodeHexDtcPayload(
    String hexStream, {
    required String serviceHeader,
    required bool forceCanCountByte,
    required List<String> out,
  }) {
    final idxHeader = hexStream.indexOf(serviceHeader);
    if (idxHeader == -1) return;

    final afterHeader = hexStream.substring(idxHeader + serviceHeader.length);
    if (afterHeader.length < 2) return;

    final bytes = _hexStringToBytes(afterHeader);
    if (bytes.isEmpty) return;

    final hasCountByte = forceCanCountByte || bytes.length.isOdd;

    int startIndex = 0;
    int? expectedCount;
    if (hasCountByte) {
      expectedCount = bytes[0];
      startIndex = 1;
      if (expectedCount == 0) return;
    }

    var decodedCount = 0;
    for (var i = startIndex; i + 1 < bytes.length; i += 2) {
      if (expectedCount != null && decodedCount >= expectedCount) {
        break;
      }
      final b1 = bytes[i];
      final b2 = bytes[i + 1];
      if (b1 == 0 && b2 == 0) {
        continue;
      }
      out.add(decodeDtcPair(b1, b2));
      decodedCount++;
    }
  }

  /// Mengubah 2 byte hex menjadi kode DTC standar SAE J2012 5 karakter.
  String decodeDtcPair(int b1, int b2) {
    final prefixIndex = (b1 >> 6) & 0x03;
    final secondDigit = (b1 >> 4) & 0x03;
    final thirdDigit = (b1 & 0x0F).toRadixString(16).toUpperCase();
    final fourthDigit = ((b2 >> 4) & 0x0F).toRadixString(16).toUpperCase();
    final fifthDigit = (b2 & 0x0F).toRadixString(16).toUpperCase();

    return '${_dtcPrefixMap[prefixIndex]}$secondDigit$thirdDigit$fourthDigit$fifthDigit';
  }

  List<int> _hexStringToBytes(String hex) {
    final bytes = <int>[];
    for (var i = 0; i + 1 < hex.length; i += 2) {
      final parsed = int.tryParse(hex.substring(i, i + 2), radix: 16);
      if (parsed != null) {
        bytes.add(parsed);
      }
    }
    return bytes;
  }

  bool _isAdapterErrorResponse(String upper) {
    return upper.contains('UNABLE TO CONNECT') ||
        upper.contains('BUS INIT') ||
        upper.contains('BUS ERROR') ||
        upper.contains('CAN ERROR') ||
        upper.contains('STOPPED') ||
        upper.contains('ERROR') ||
        upper.trim() == '?';
  }
}
