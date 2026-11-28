import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/core/errors/obd_exception.dart';
import 'package:scanner_mobil/domain/protocol/obd_parser.dart';

void main() {
  const parser = ObdParser();

  group('Mode 01 Dasar & ATRV parsing', () {
    test('parseRpm menghitung ((A*256)+B)/4 dengan dan tanpa spasi', () {
      expect(parser.parseRpm('410C1AF8'), closeTo(1726.0, 0.01));
      expect(parser.parseRpm('SEARCHING...\r\n41 0C 0B B8'), closeTo(750.0, 0.01));
      expect(parser.parseRpm('NO DATA'), isNull);
    });

    test('parseSpeedKmh, Coolant, Load, Throttle & ATRV', () {
      expect(parser.parseSpeedKmh('410D3C'), 60);
      expect(parser.parseCoolantTempC('410582'), 90);
      expect(parser.parseEngineLoadPercent('4104FF'), closeTo(100.0, 0.1));
      expect(parser.parseThrottlePositionPercent('411180'), closeTo(50.19, 0.1));
      expect(parser.parseBatteryVoltage('13.9V'), closeTo(13.9, 0.001));
    });
  });

  group('Mode 01 Parameter Mekanik Pro & I/M Readiness', () {
    test('parseStftPercent & parseLtftPercent menghitung ((A-128)*100)/128', () {
      expect(parser.parseStftPercent('410680'), closeTo(0.0, 0.01));
      expect(parser.parseStftPercent('410688'), closeTo(6.25, 0.01));
      expect(parser.parseLtftPercent('410778'), closeTo(-6.25, 0.01));
    });

    test('parseMapKpa, Timing Advance, IAT, MAF, dan O2 B1S1', () {
      expect(parser.parseMapKpa('410B42'), 66);
      expect(parser.parseTimingAdvanceDeg('410EA8'), closeTo(20.0, 0.01)); // 168/2 - 64 = 20
      expect(parser.parseIntakeAirTempC('410F4B'), 35); // 75 - 40 = 35°C
      expect(parser.parseMafGramsPerSec('411004B0'), closeTo(12.0, 0.01)); // 1200 / 100
      expect(parser.parseO2VoltageB1S1('41145A'), closeTo(0.45, 0.01)); // 90 / 200
    });

    test('parseImReadiness mengurai MIL, jumlah DTC, dan status monitor', () {
      final status = parser.parseImReadiness('410182076504');
      expect(status, isNotNull);
      expect(status!.milOn, isTrue);
      expect(status.dtcCount, 2);
      expect(status.isDiesel, isFalse);

      final evap = status.monitors.firstWhere((m) => m.name == 'Sistem EVAP');
      expect(evap.supported, isTrue);
      expect(evap.completed, isFalse);

      final o2 = status.monitors.firstWhere((m) => m.name == 'Sensor Oksigen (O2)');
      expect(o2.supported, isTrue);
      expect(o2.completed, isTrue);
    });
  });

  group('Mode 02 Freeze Frame, Mode 03/07/0A DTC, Mode 04 & Mode 0902 VIN', () {
    test('Freeze Frame Mode 02 mengurai DTC pemicu, RPM, Speed, Coolant, Load', () {
      expect(parser.parseFreezeFrameDtc('4202000133'), 'P0133');
      expect(parser.parseFreezeFrameRpm('420C002328'), closeTo(2250.0, 0.01));
      expect(parser.parseFreezeFrameSpeed('420D003C'), 60);
      expect(parser.parseFreezeFrameCoolant('42050084'), 92);
      expect(parser.parseFreezeFrameLoad('42040078'), closeTo(47.05, 0.1));
    });

    test('parseDtcResponse mendukung Stored (03), Pending (07), dan Permanent (0A)', () {
      expect(parser.parseDtcResponse('430201330300'), ['P0133', 'P0300']);
      expect(parser.parsePendingDtcResponse('47010420'), ['P0420']);
      expect(parser.parsePermanentDtcResponse('4A010133'), ['P0133']);
      expect(parser.parseDtcResponse('NO DATA'), isEmpty);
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

    test('parseVinResponse mengurai VIN 17 karakter dari respons multi-frame 0902', () {
      const vinResponse = '''
014
0:4902014D484B56
1:314241324A4B4B
2:303132333435
''';
      expect(parser.parseVinResponse(vinResponse), 'MHKV1BA2JKK012345');
      expect(parser.parseVinResponse('NO DATA'), isNull);
    });

    test('isClearDtcSuccess & isSuspectedCloneV21', () {
      expect(parser.isClearDtcSuccess('44'), isTrue);
      expect(parser.isClearDtcSuccess('ERROR'), isFalse);
      expect(parser.isSuspectedCloneV21('ELM327 v2.1'), isTrue);
      expect(parser.isSuspectedCloneV21('ELM327 v1.5'), isFalse);
    });
  });
}
