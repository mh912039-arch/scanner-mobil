import '../../core/errors/obd_exception.dart';

/// Parser murni untuk respons mentah ELM327 (OBD-II Mode 01, ATRV, Mode 03, Mode 04, ATI).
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

  /// Mengekstrak byte data (`A`, `B`, ...) setelah header `41 <PID>`.
  /// Mendukung respons dengan spasi (`41 0C 1A F8`), tanpa spasi (`410C1AF8`),
  /// multi-baris (`SEARCHING...`), maupun echo (`010C`).
  List<int>? extractMode01Bytes(String pidByteHex, String rawResponse) {
    final upper = rawResponse.toUpperCase();
    if (_isAdapterErrorResponse(upper) || upper.contains('NO DATA')) {
      return null;
    }

    final targetHeader = '41${pidByteHex.toUpperCase()}';
    final lines = upper.split(RegExp(r'[\r\n]+'));

    for (final rawLine in lines) {
      final cleanLine = rawLine.replaceAll(_nonHexRegExp, '');
      final headerIndex = cleanLine.indexOf(targetHeader);
      if (headerIndex == -1) continue;

      final payloadHex = cleanLine.substring(headerIndex + targetHeader.length);
      if (payloadHex.length < 2) continue;

      final bytes = <int>[];
      for (var i = 0; i + 1 < payloadHex.length; i += 2) {
        final byteValue = int.tryParse(payloadHex.substring(i, i + 2), radix: 16);
        if (byteValue != null) {
          bytes.add(byteValue);
        }
      }
      if (bytes.isNotEmpty) {
        return bytes;
      }
    }

    return null;
  }

  /// Mengurai respons Mode `03` (Baca DTC) baik single-frame maupun multi-frame CAN
  /// serta protokol ISO 9141-2 / KWP2000 menjadi daftar kode 5 karakter (`P0133`, dll).
  ///
  /// Melempar [ObdProtocolException] jika ECU mengembalikan kegagalan komunikasi
  /// seperti `UNABLE TO CONNECT` atau `BUS ERROR` agar UI tidak salah mengira 0 DTC.
  List<String> parseDtcResponse(String rawResponse) {
    final upper = rawResponse.trim().toUpperCase();
    if (upper.isEmpty || upper.contains('NO DATA')) {
      return const [];
    }

    if (_isAdapterErrorResponse(upper)) {
      throw ObdProtocolException(
        'ECU tidak merespons permintaan baca DTC ($upper). Pastikan kunci kontak ON.',
      );
    }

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
          // Abaikan baris panjang pesan ISO-TP (mis. "00A", "00E").
          continue;
        }
        final withoutPrefix = line.replaceFirst(_canFramePrefixRegExp, '');
        final hexOnly = withoutPrefix.replaceAll(_nonHexRegExp, '');
        combinedBuffer.write(hexOnly);
      }
      _decodeHexDtcPayload(
        combinedBuffer.toString(),
        forceCanCountByte: true,
        out: result,
      );
    } else {
      for (final line in lines) {
        final hexOnly = line.replaceAll(_nonHexRegExp, '');
        if (hexOnly == '03' || !hexOnly.contains('43')) {
          continue;
        }
        _decodeHexDtcPayload(
          hexOnly,
          forceCanCountByte: false,
          out: result,
        );
      }
    }

    return result.toSet().toList();
  }

  /// Memastikan Mode `04` (Clear DTC) diterima oleh ECU (`44` atau `OK`).
  bool isClearDtcSuccess(String rawResponse) {
    final upper = rawResponse.toUpperCase();
    if (_isAdapterErrorResponse(upper)) return false;
    final cleanHex = upper.replaceAll(_nonHexRegExp, '');
    return cleanHex.contains('44') || upper.contains('OK');
  }

  void _decodeHexDtcPayload(
    String hexStream, {
    required bool forceCanCountByte,
    required List<String> out,
  }) {
    final idx43 = hexStream.indexOf('43');
    if (idx43 == -1) return;

    final after43 = hexStream.substring(idx43 + 2);
    if (after43.length < 2) return;

    final bytes = <int>[];
    for (var i = 0; i + 1 < after43.length; i += 2) {
      final parsed = int.tryParse(after43.substring(i, i + 2), radix: 16);
      if (parsed != null) {
        bytes.add(parsed);
      }
    }
    if (bytes.isEmpty) return;

    // Pada CAN (ISO 15765-4), byte pertama setelah 43 adalah jumlah DTC.
    // Pada ISO 9141-2 / KWP2000, setelah 43 langsung berisi pasangan 2-byte (total genap).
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
        continue; // Abaikan padding 00 00.
      }
      out.add(decodeDtcPair(b1, b2));
      decodedCount++;
    }
  }

  /// Mengubah 2 byte hex menjadi kode DTC standar SAE J2012 5 karakter.
  /// Contoh: `0x01, 0x33` -> `P0133`.
  String decodeDtcPair(int b1, int b2) {
    final prefixIndex = (b1 >> 6) & 0x03;
    final secondDigit = (b1 >> 4) & 0x03;
    final thirdDigit = (b1 & 0x0F).toRadixString(16).toUpperCase();
    final fourthDigit = ((b2 >> 4) & 0x0F).toRadixString(16).toUpperCase();
    final fifthDigit = (b2 & 0x0F).toRadixString(16).toUpperCase();

    return '${_dtcPrefixMap[prefixIndex]}$secondDigit$thirdDigit$fourthDigit$fifthDigit';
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
