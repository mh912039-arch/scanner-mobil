import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/core/errors/obd_exception.dart';
import 'package:scanner_mobil/domain/protocol/obd_parser.dart';

void main() {
  const parser = ObdParser();

  group('Mode 01 & ATRV parsing', () {
    test('parseRpm menghitung ((A*256)+B)/4 dengan dan tanpa spasi', () {
      expect(parser.parseRpm('410C1AF8'), closeTo(1726.0, 0.01));
      expect(parser.parseRpm('SEARCHING...\r\n41 0C 0B B8'), closeTo(750.0, 0.01));
      expect(parser.parseRpm('NO DATA'), isNull);
    });

    test('parseSpeedKmh mengurai nilai A langsung dalam km/h', () {
      expect(parser.parseSpeedKmh('410D3C'), 60);
      expect(parser.parseSpeedKmh('41 0D 00'), 0);
    });

    test('parseCoolantTempC menghitung A - 40 dalam Celcius', () {
      expect(parser.parseCoolantTempC('410582'), 90); // 0x82 = 130 -> 90°C
      expect(parser.parseCoolantTempC('410528'), 0); // 0x28 = 40 -> 0°C
    });

    test('parseEngineLoadPercent dan parseThrottlePositionPercent', () {
      expect(parser.parseEngineLoadPercent('4104FF'), closeTo(100.0, 0.1));
      expect(parser.parseThrottlePositionPercent('411180'), closeTo(50.19, 0.1));
    });

    test('parseBatteryVoltage mengurai string voltase ATRV', () {
      expect(parser.parseBatteryVoltage('12.6V'), closeTo(12.6, 0.001));
      expect(parser.parseBatteryVoltage('14.2 V'), closeTo(14.2, 0.001));
      expect(parser.parseBatteryVoltage('ERROR'), isNull);
    });
  });

  group('Mode 03 & Mode 04 DTC parsing', () {
    test('decodeDtcPair mengurai prefix P, C, B, U dengan benar', () {
      expect(parser.decodeDtcPair(0x01, 0x33), 'P0133');
      expect(parser.decodeDtcPair(0x40, 0x35), 'C0035');
      expect(parser.decodeDtcPair(0x80, 0x01), 'B0001');
      expect(parser.decodeDtcPair(0xC1, 0x00), 'U0100');
    });

    test('parseDtcResponse mendukung CAN single-frame dengan count byte', () {
      expect(parser.parseDtcResponse('430201330300'), ['P0133', 'P0300']);
      expect(parser.parseDtcResponse('4300'), isEmpty);
      expect(parser.parseDtcResponse('NO DATA'), isEmpty);
    });

    test('parseDtcResponse mendukung ISO9141/KWP2000 padded 6 byte', () {
      expect(parser.parseDtcResponse('43 01 33 00 00 00 00'), ['P0133']);
    });

    test('parseDtcResponse mendukung multi-frame CAN ISO-TP', () {
      const multiFrame = '''
00E
0:430401330300
1:042001710000
''';
      expect(
        parser.parseDtcResponse(multiFrame),
        ['P0133', 'P0300', 'P0420', 'P0171'],
      );
    });

    test('parseDtcResponse melempar ObdProtocolException saat UNABLE TO CONNECT', () {
      expect(
        () => parser.parseDtcResponse('UNABLE TO CONNECT'),
        throwsA(isA<ObdProtocolException>()),
      );
    });

    test('isClearDtcSuccess memvalidasi respons Mode 04', () {
      expect(parser.isClearDtcSuccess('44'), isTrue);
      expect(parser.isClearDtcSuccess('OK'), isTrue);
      expect(parser.isClearDtcSuccess('ERROR'), isFalse);
    });

    test('isSuspectedCloneV21 mendeteksi firmware kloning v2.1', () {
      expect(parser.isSuspectedCloneV21('ELM327 v2.1'), isTrue);
      expect(parser.isSuspectedCloneV21('ELM327 v1.5'), isFalse);
    });
  });
}
